#import "PlayerViewController+Private.h"
#import "ConfigManager.h"

// macOS 26 SDK 已从公开头文件中移除 AVURLAssetHTTPHeaderFieldsKey 的声明，
// 但该符号仍由 AVFoundation 导出并在运行时生效，故在此手动声明以附带自定义请求头。
extern NSString * const AVURLAssetHTTPHeaderFieldsKey;

@implementation PlayerViewController (Playback)

- (void)rebuildSourcePopup {
    [self.sourcePopup removeAllItems];
    for (TVPlaySource *source in self.sources) {
        [self.sourcePopup addItemWithTitle:source.name];
    }
    if (self.sources.count > 0) {
        [self.sourcePopup selectItemAtIndex:0];
    }
}

- (void)rebuildEpisodePopup {
    [self.episodePopup removeAllItems];
    if (self.sourceIndex < (NSInteger)self.sources.count) {
        NSArray<TVEpisode *> *episodes = self.sources[self.sourceIndex].episodes;
        for (TVEpisode *episode in episodes) {
            [self.episodePopup addItemWithTitle:episode.name];
        }
        if (episodes.count > 0) {
            [self.episodePopup selectItemAtIndex:0];
        }
    }
}

- (void)sourceChanged:(NSPopUpButton *)sender {
    if (self.liveLines.count > 0) {
        self.liveLineIndex = sender.indexOfSelectedItem;
        self.liveTriedLines = 0;
        [self playCurrentLiveLine];
        return;
    }
    self.sourceIndex = sender.indexOfSelectedItem;
    self.episodeIndex = 0;
    [self rebuildEpisodePopup];
    [self playCurrentEpisode];
}

- (void)rebuildLiveLinePopup {
    [self.sourcePopup removeAllItems];
    for (TVLiveLine *line in self.liveLines) {
        NSString *title = line.name.length > 0 ? line.name : (line.sourceName ?: @"线路");
        [self.sourcePopup addItemWithTitle:title];
    }
    if (self.liveLineIndex >= 0 && self.liveLineIndex < (NSInteger)self.liveLines.count) {
        [self.sourcePopup selectItemAtIndex:self.liveLineIndex];
    } else if (self.liveLines.count > 0) {
        [self.sourcePopup selectItemAtIndex:0];
    }
}

- (void)playCurrentLiveLine {
    if (self.liveLineIndex < 0 || self.liveLineIndex >= (NSInteger)self.liveLines.count) return;
    if (self.sourcePopup.indexOfSelectedItem != self.liveLineIndex) {
        [self.sourcePopup selectItemAtIndex:self.liveLineIndex];
    }
    [self playURL:self.liveLines[self.liveLineIndex].url];
}

- (void)episodeChanged:(NSPopUpButton *)sender {
    self.episodeIndex = sender.indexOfSelectedItem;
    [self playCurrentEpisode];
}

- (void)playCurrentEpisode {
    if (self.sourceIndex < 0 || self.sourceIndex >= (NSInteger)self.sources.count) return;
    NSArray<TVEpisode *> *episodes = self.sources[self.sourceIndex].episodes;
    if (self.episodeIndex < 0 || self.episodeIndex >= (NSInteger)episodes.count) return;
    // 点播：按“跳过片头”设置，从指定时间点开始播放（续播由 resumeVideo 覆盖）
    self.pendingSeekTime = self.video.skipIntroSeconds;
    [self playURL:episodes[self.episodeIndex].url];
}

- (void)playURL:(NSString *)urlString {
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) return;

    [self.stallRecoveryTimer invalidate];
    self.stallRecoveryTimer = nil;

    [self preflightURL:url completion:^(BOOL reachable, NSInteger httpStatus) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!reachable || (httpStatus > 0 && httpStatus >= 400)) {
                if (self.liveChannels.count > 0) {
                    [self handlePlaybackFailure];
                } else {
                    [self showNetworkErrorAlert];
                }
                return;
            }
            [self actuallyPlayURL:urlString];
        });
    }];
}

- (void)actuallyPlayURL:(NSString *)urlString {
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) return;

    if (self.useVLC) {
        [self setLoadingVisible:YES];
        [self.vlcPlayerView playURL:urlString];
        [self applyPlaybackRate];
        [self updatePlayPauseButton];
        if (self.pendingSeekTime > 0) {
            NSTimeInterval time = self.pendingSeekTime;
            self.pendingSeekTime = 0;
            [self.vlcPlayerView seekToTime:time];
        }
        [self.vlcTickTimer invalidate];
        __weak typeof(self) weakSelf = self;
        self.vlcTickTimer = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer * _Nonnull timer) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) return;
            [strongSelf updateVLCLoadingIndicator];
            [strongSelf handlePlaybackTimeTick];
        }];
        return;
    }

    [self _cleanupAVPlayerItem];

    // 通过 AVURLAsset 附带 User-Agent 与 Referer 请求头，避免反盗链站点（如 zb.php）无 Referer 时被 302 到首页
    NSMutableDictionary<NSString *, NSString *> *headerFields = [NSMutableDictionary dictionary];
    headerFields[@"User-Agent"] = TVBoxHTTPUserAgent;
    NSString *referer = [ConfigManager refererForURL:url];
    if (referer.length > 0) {
        headerFields[@"Referer"] = referer;
    }
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:url options:@{AVURLAssetHTTPHeaderFieldsKey: headerFields}];
    AVPlayerItem *item = [AVPlayerItem playerItemWithAsset:asset];
    item.preferredForwardBufferDuration = (self.video != nil) ? 30.0 : 3.0;
    // 使用 Varispeed 音调算法，以支持 2.0 倍以上的高速播放
    item.audioTimePitchAlgorithm = AVAudioTimePitchAlgorithmVarispeed;
    self.currentItem = item;
    [item addObserver:self forKeyPath:@"status" options:NSKeyValueObservingOptionNew context:PlayerItemStatusContext];
    [item addObserver:self forKeyPath:@"playbackBufferEmpty" options:NSKeyValueObservingOptionNew context:PlayerBufferContext];
    [item addObserver:self forKeyPath:@"playbackLikelyToKeepUp" options:NSKeyValueObservingOptionNew context:PlayerBufferContext];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(playerItemDidPlayToEndTime:) name:AVPlayerItemDidPlayToEndTimeNotification object:item];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(playerItemDidStall:) name:AVPlayerItemPlaybackStalledNotification object:item];

    AVPlayer *player = self.playerView.player;
    if (!player) {
        player = [[AVPlayer alloc] init];
        self.playerView.player = player;
        [self installPlaybackTimeObserver];
    }
    [player replaceCurrentItemWithPlayerItem:item];
    [player play];
    [self applyPlaybackRate];
    [self updatePlayPauseButton];
}
@end