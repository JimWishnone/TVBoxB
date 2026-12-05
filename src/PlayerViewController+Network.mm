#import "PlayerViewController+Private.h"
#import "ConfigManager.h"
#import "TVLiveSourceParser.h"

@implementation PlayerViewController (Network)

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary<NSKeyValueChangeKey,id> *)change context:(void *)context {
    if (context == PlayerItemStatusContext) {
        AVPlayerItem *item = (AVPlayerItem *)object;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (item.status == AVPlayerItemStatusFailed) {
                [self handlePlaybackFailure];
            } else if (item.status == AVPlayerItemStatusReadyToPlay) {
                self.liveTriedLines = 0;
                self.liveRefreshAttempted = NO;
                if (self.pendingSeekTime > 0) {
                    NSTimeInterval time = self.pendingSeekTime;
                    self.pendingSeekTime = 0;
                    [self.playerView.player seekToTime:CMTimeMakeWithSeconds(time, NSEC_PER_SEC)
                                       toleranceBefore:kCMTimeZero
                                        toleranceAfter:kCMTimeZero];
                }
            }
        });
        return;
    }
    if (context == PlayerBufferContext) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self updateLoadingIndicator];
        });
        return;
    }
    [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
}

// 显示 / 隐藏网络加载缓存等待提示，并同步控制指示器动画
- (void)setLoadingVisible:(BOOL)visible {
    self.loadingContainer.hidden = !visible;
    if (visible) {
        [self.loadingIndicator startAnimation:nil];
    } else {
        [self.loadingIndicator stopAnimation:nil];
    }
}

// 根据当前播放项缓冲状态决定是否显示等待提示：缓冲不足或尚未缓冲完成时显示，加载完成后隐藏
- (void)updateLoadingIndicator {
    AVPlayerItem *item = self.currentItem;
    if (!item) {
        [self setLoadingVisible:NO];
        return;
    }
    BOOL buffering = item.isPlaybackBufferEmpty || !item.isPlaybackLikelyToKeepUp;
    [self setLoadingVisible:buffering];
}

// VLC 没有 AVPlayerItem 的缓冲 KVO，按 libVLC 播放状态实时刷新等待提示。
// 仅在显示状态需要变化时调用，避免每 0.5 秒重启一次指示器动画。
- (void)updateVLCLoadingIndicator {
    BOOL buffering = [self.vlcPlayerView isBuffering];
    if (self.loadingContainer.hidden == buffering) {
        [self setLoadingVisible:buffering];
    }
}

// 直播视频无法正确播放时，自动切换到下一线路；所有线路都尝试过后，尝试重新拉取数据源刷新地址
- (void)handlePlaybackFailure {
    if (self.liveLines.count > 1 && self.liveTriedLines < (NSInteger)self.liveLines.count) {
        self.liveTriedLines++;
        NSInteger next = self.liveLineIndex + 1;
        if (next >= (NSInteger)self.liveLines.count) next = 0;
        self.liveLineIndex = next;
        [self.sourcePopup selectItemAtIndex:next];
        [self playCurrentLiveLine];
        return;
    }

    // 所有线路均失败：尝试从所属数据源重新拉取最新频道地址（应对签名直播地址过期）
    if ([self refreshLiveChannelFromSourceAndRetry]) {
        return;
    }
    [self showNetworkErrorAlert];
}

// 从当前频道所属数据源重新拉取最新频道列表，刷新同源频道的播放地址后重试当前线路。
// 返回 YES 表示已发起异步重试；返回 NO 表示无数据源地址或本次已重试过，由调用方展示错误。
- (BOOL)refreshLiveChannelFromSourceAndRetry {
    if (self.liveRefreshPending || self.liveRefreshAttempted) return NO;
    if (self.liveChannelIndex < 0 || self.liveChannelIndex >= (NSInteger)self.liveChannels.count) return NO;

    TVLiveChannel *channel = self.liveChannels[self.liveChannelIndex];
    NSString *channelName = channel.name;

    NSString *sourceURL = nil;
    for (TVLiveLine *line in (channel.lines ?: @[])) {
        if (line.sourceURL.length > 0) {
            sourceURL = line.sourceURL;
            break;
        }
    }
    if (sourceURL.length == 0) return NO;

    NSURL *url = [NSURL URLWithString:sourceURL];
    if (!url) return NO;

    self.liveRefreshAttempted = YES;
    self.liveRefreshPending = YES;
    [self setLoadingVisible:YES];

    NSInteger expectedIndex = self.liveChannelIndex;
    [[ConfigManager sharedManager] fetchStringFromURL:url completion:^(NSString * _Nullable text, NSError * _Nullable error) {
        self.liveRefreshPending = NO;

        // 重试期间用户可能已切换频道，仅在仍停留于同一频道时刷新并重试
        if (self.liveChannelIndex != expectedIndex ||
            ![self.liveChannels[self.liveChannelIndex].name isEqualToString:(channelName ?: @"")]) {
            [self setLoadingVisible:NO];
            return;
        }

        // 以频道名为键建立最新地址映射，一次拉取刷新所有同源频道
        NSMutableDictionary<NSString *, NSString *> *freshByChannelName = [NSMutableDictionary dictionary];
        if (!error && text.length > 0) {
            for (TVLiveChannel *parsed in [TVLiveSourceParser parseLiveChannelsFromText:text]) {
                if (parsed.name.length > 0 && parsed.url.length > 0) {
                    freshByChannelName[parsed.name] = parsed.url;
                }
            }
        }

        for (TVLiveChannel *c in self.liveChannels) {
            BOOL sameSource = NO;
            for (TVLiveLine *line in (c.lines ?: @[])) {
                if ([line.sourceURL isEqualToString:sourceURL]) {
                    sameSource = YES;
                    break;
                }
            }
            if (!sameSource) continue;
            NSString *freshURL = freshByChannelName[c.name];
            if (freshURL.length == 0) continue;
            c.url = freshURL;
            if (c.lines.count > 0) {
                for (TVLiveLine *line in c.lines) {
                    line.url = freshURL;
                }
            } else {
                TVLiveLine *line = [[TVLiveLine alloc] init];
                line.sourceName = @"默认";
                line.name = @"默认";
                line.url = freshURL;
                line.sourceURL = sourceURL;
                c.lines = @[line];
            }
        }

        if (channel.url.length == 0 && channel.lines.count == 0) {
            [self showNetworkErrorAlert];
            return;
        }

        // 更新当前线路列表后从头重试（不调用 applyCurrentLiveChannel，避免清空已重试标记导致循环重试）
        self.liveLines = channel.lines ?: @[];
        self.liveLineIndex = 0;
        self.liveTriedLines = 0;
        [self rebuildLiveLinePopup];
        [self playCurrentLiveLine];
    }];
    return YES;
}

- (void)showNetworkErrorAlert {
    [self setLoadingVisible:NO];
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = @"网络有问题";
    alert.informativeText = @"检查网络连接";
    alert.alertStyle = NSAlertStyleWarning;
    [alert addButtonWithTitle:@"好的"];
    NSWindow *window = self.view.window;
    if (window) {
        [alert beginSheetModalForWindow:window completionHandler:nil];
    } else {
        [alert runModal];
    }
}

// 播放断流（缓冲停滞）通知：直播在超时后仍未恢复时自动切换下一线路；点播交由 AVPlayer 自动缓冲恢复。
- (void)playerItemDidStall:(NSNotification *)note {
    if (note.object != self.currentItem) return; // 已切换到其他内容，忽略过期通知
    if (self.video != nil) return;               // 点播由更大缓冲配合 AVPlayer 自动恢复
    if (self.liveLines.count <= 1) return;

    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.stallRecoveryTimer) return; // 已在等待恢复，避免重复创建定时器

        __weak typeof(self) weakSelf = self;
        self.stallRecoveryTimer = [NSTimer scheduledTimerWithTimeInterval:5.0 repeats:NO block:^(NSTimer * _Nonnull timer) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) return;
            strongSelf.stallRecoveryTimer = nil;
            // 超时后仍处于缓冲不足状态才切换线路，避免误伤已恢复的播放
            AVPlayerItem *item = strongSelf.currentItem;
            if (item && !item.isPlaybackLikelyToKeepUp) {
                [strongSelf handlePlaybackFailure];
            }
        }];
    });
}


- (void)preflightURL:(NSURL *)url completion:(void (^)(BOOL reachable, NSInteger httpStatus))completion {
    NSString *scheme = url.scheme.lowercaseString;
    if (![scheme isEqualToString:@"http"] && ![scheme isEqualToString:@"https"]) {
        if (completion) completion(YES, 0);
        return;
    }

    NSMutableURLRequest *headRequest = [NSMutableURLRequest requestWithURL:url];
    headRequest.HTTPMethod = @"HEAD";
    headRequest.timeoutInterval = 5.0;
    [headRequest setValue:TVBoxHTTPUserAgent forHTTPHeaderField:@"User-Agent"];
    [headRequest setValue:@"*/*" forHTTPHeaderField:@"Accept"];
    // 附带 Referer，避免反盗链站点无 Referer 时被 302 到首页而误判可达
    NSString *referer = [ConfigManager refererForURL:url];
    if (referer.length > 0) {
        [headRequest setValue:referer forHTTPHeaderField:@"Referer"];
    }

    NSURLSession *session = [NSURLSession sharedSession];
    NSURLSessionDataTask *task = [session dataTaskWithRequest:headRequest completionHandler:^(NSData * _Nullable data, NSURLResponse * _Nullable response, NSError * _Nullable error) {
        if (error) {
            NSLog(@"[Preflight] HEAD %@ -> ERROR: %@", url.absoluteString, error.localizedDescription);
            if (completion) completion(NO, 0);
            return;
        }
        NSInteger status = 0;
        if ([response isKindOfClass:[NSHTTPURLResponse class]]) {
            status = ((NSHTTPURLResponse *)response).statusCode;
        }
        NSLog(@"[Preflight] HEAD %@ -> status=%ld", url.absoluteString, (long)status);
        if (completion) completion(YES, status);
    }];
    [task resume];
}
@end