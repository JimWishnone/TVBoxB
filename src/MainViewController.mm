#import "MainViewController+Private.h"

@implementation MainViewController

- (void)loadView {
    self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 1080, 700)];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.config = [ConfigManager sharedManager];
    self.videos = @[];
    self.searchResults = @[];
    self.liveChannels = @[];
    self.displayedLiveChannels = @[];
    self.sourceRows = @[];
    self.unavailableSourceURLs = [NSMutableSet set];
    self.selectedCategoryId = 0;
    self.historyItems = [NSMutableArray array];
    self.favoritesItems = [NSMutableArray array];

    [self buildUI];
    [self loadHistory];
    [self loadFavorites];
    [self loadSearchKeywords];
    [self rebuildSearchKeywordsBar];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleReloadConfig:)
                                                 name:@"TVBoxReloadConfig"
                                               object:nil];
    // 主题切换后同步窗口底色，让标题栏与内容区融为一体
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleThemeDidChange:)
                                                 name:TVAuroraThemeDidChangeNotification
                                               object:nil];
    // Cmd+Tab 切换窗口焦点时，macOS 26+ 可能丢弃 layer 缓存内容且不再触发重绘。
    // viewDidLoad 阶段 self.view.window 尚为 nil，故用 object:nil 注册，再在回调内过滤。
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleWindowKeyStatusChanged:)
                                                 name:NSWindowDidBecomeKeyNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleWindowKeyStatusChanged:)
                                                 name:NSWindowDidResignKeyNotification
                                               object:nil];
    [self applyWindowCanvasColor];
    [self reloadConfig];
}

// 窗口焦点切换（如 Cmd+Tab 切走再切回）后强制重绘侧边栏选中态。
// 延迟到下一帧执行，确保窗口 backing store 已恢复后再刷新。
- (void)handleWindowKeyStatusChanged:(NSNotification *)note {
    // 只处理主窗体自身的焦点切换，忽略 VLC 播放器等其它窗口
    if (note.object != self.view.window) return;
    // 延迟到下一帧执行，确保窗口 backing store 已恢复后再强制重绘
    dispatch_async(dispatch_get_main_queue(), ^{
        [self refreshSidebarCellStyles];
    });
}

// 将窗口背景色设为 Aurora 画布色（暖白 / 暖黑），并让标题栏透明融合
- (void)applyWindowCanvasColor {
    NSWindow *window = self.view.window;
    if (!window) return;
    window.backgroundColor = [TVAuroraTheme canvasColor];
    if (@available(macOS 11.0, *)) {
        window.titlebarAppearsTransparent = YES;
    }
}

- (void)handleThemeDidChange:(NSNotification *)note {
    [self applyWindowCanvasColor];
    [self refreshSidebarCellStyles];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

#pragma mark - 工具

- (void)setStatus:(NSString *)text {
    self.statusLabel.stringValue = text ?: @"";
}

#pragma mark - 关于（邮箱操作）

- (void)copySupportEmailAction:(id)sender {
    NSPasteboard *pasteboard = [NSPasteboard generalPasteboard];
    [pasteboard clearContents];
    [pasteboard setString:@"ibmos_2@163.com" forType:NSPasteboardTypeString];
    [self setStatus:@"邮箱地址 ibmos_2@163.com 已复制到剪贴板"];
}

- (void)sendSupportEmailAction:(id)sender {
    NSURL *url = [NSURL URLWithString:@"mailto:ibmos_2@163.com"];
    if (url) {
        [[NSWorkspace sharedWorkspace] openURL:url];
    }
}

@end