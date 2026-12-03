#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>

NS_ASSUME_NONNULL_BEGIN

// 主题模式：跟随系统 / 浅色 / 深色
typedef NS_ENUM(NSInteger, TVThemeMode) {
    TVThemeModeSystem = 0,
    TVThemeModeLight  = 1,
    TVThemeModeDark   = 2,
};

// 主题模式变化后发出的通知（对象为 TVAuroraTheme.shared）
FOUNDATION_EXPORT NSNotificationName const TVAuroraThemeDidChangeNotification;

#pragma mark - Aurora 暖调设计系统
// 与 TVBox-macOS SwiftUI 版 DesignSystem.swift 对齐的暖调视觉规范：
// 品牌渐变 暖珊瑚 #FF7A5C → 玫红 #F04E86 → 紫罗兰 #8B5CF6；
// 画布 深色 #181319 / 浅色 #FAF3ED；玻璃卡片、发光描边、环境光晕。

@interface TVAuroraTheme : NSObject
+ (instancetype)shared;

// 当前主题模式（持久化于 NSUserDefaults，键 TVBoxThemeMode）
@property (nonatomic, assign) TVThemeMode mode;
// 将主题应用到整个应用（NSApp.appearance），切换后系统控件立即变色
- (void)applyMode;

#pragma mark Aurora 调色板（固定色）
+ (NSColor *)coral;        // #FF7A5C 渐变起点
+ (NSColor *)rose;         // #F04E86 渐变中段 / 主强调
+ (NSColor *)violet;       // #8B5CF6 渐变终点
+ (NSColor *)coralDeep;    // #E8552F 加深一档（浅色模式文字/小元素）
+ (NSColor *)roseDeep;     // #D6336F
+ (NSColor *)violetDeep;   // #7A3FE0
+ (NSColor *)accent;       // #E0457C 单色强调（tint / 聚焦环 / 光晕）

#pragma mark 语义色（动态，随深浅模式自动切换）
+ (NSColor *)canvasColor;         // 画布底色：深 #181319 / 浅 #FAF3ED
+ (NSColor *)cardFillColor;       // 卡片填充：深 white 6.5% / 浅 white 92%
+ (NSColor *)borderColor;         // 描边：深 white 12% / 浅 black 7%
+ (NSColor *)strongBorderColor;   // 强描边：深 white 22% / 浅 black 12%
+ (NSColor *)ambientCoral;        // 环境光珊瑚：深 16% / 浅 9%
+ (NSColor *)ambientViolet;       // 环境光紫罗兰：深 12% / 浅 5.5%

#pragma mark 工具
+ (NSColor *)dynamicLight:(NSColor *)light dark:(NSColor *)dark;
+ (BOOL)isDarkAppearance:(nullable NSAppearance *)appearance;
// 品牌渐变（coral → rose → violet），angle 为绘制方向角度
+ (NSGradient *)brandGradient:(CGFloat)angle;
// 环境光渐变层（canvas 底 + 珊瑚/紫罗兰低透明度叠加），返回叠加层供 addSubview 使用
+ (CAGradientLayer *)makeAmbientGradientLayer;
@end

#pragma mark - 画布背景视图
// layer 背景 = 画布色，随深浅模式自动切换
@interface TVCanvasView : NSView
@end

#pragma mark - Aurora 环境光背景视图
// 画布底色 + 低透明度极光渐变（左上珊瑚 → 下方紫罗兰），随深浅模式自动切换
@interface TVAuroraAmbientView : NSView
@end

#pragma mark - 主题选择卡片按钮（设置页）
// 圆角 12 的玻璃卡片按钮：选中态品牌渐变描边 + 光晕 + 勾选徽章
@interface TVThemeOptionButton : NSButton
@property (nonatomic, assign, getter=isThemeSelected) BOOL themeSelected;
@end

#pragma mark - 侧边栏渐变胶囊单元格视图
// macOS 26+ 新设计系统会忽略 NSTableRowView 的 drawSelectionInRect 自定义绘制，
// 因此侧边栏选中态改为在 cell 内部绘制 Aurora 品牌渐变胶囊。
// 使用方式：tableView.selectionHighlightStyle = None，由外部维护选中状态。
@interface TVSidebarCellView : NSTableCellView
- (void)setAuroraSelected:(BOOL)selected;
@end

#pragma mark - 胶囊按钮（分类标签 / 搜索关键词 chip）
// 未选中：半透明填充 + 细描边；选中：品牌渐变填充 + 白字 + 光晕
@interface TVChipButton : NSButton
@property (nonatomic, assign, getter=isChipSelected) BOOL chipSelected;
@end

#pragma mark - 品牌渐变主操作按钮（刷新 / 搜索 / 保存等）
// 圆角 8 的品牌渐变填充按钮：白字白图标 + 玫红光晕
@interface TVGradientButton : NSButton
@end

NS_ASSUME_NONNULL_END