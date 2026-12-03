#import "TVAuroraTheme.h"

NSNotificationName const TVAuroraThemeDidChangeNotification = @"TVAuroraThemeDidChange";

static NSString * const kTVBoxThemeModeKey = @"TVBoxThemeMode";

#pragma mark - 辅助

static inline NSColor *TVHexColor(unsigned int hex, CGFloat alpha) {
    return [NSColor colorWithSRGBRed:((hex >> 16) & 0xFF) / 255.0
                               green:((hex >> 8) & 0xFF) / 255.0
                                blue:(hex & 0xFF) / 255.0
                               alpha:alpha];
}

static inline NSColor *TVWhiteAlpha(CGFloat alpha) {
    return [NSColor colorWithWhite:1.0 alpha:alpha];
}

static inline NSColor *TVBlackAlpha(CGFloat alpha) {
    return [NSColor colorWithWhite:0.0 alpha:alpha];
}

// 将动态 NSColor 按指定外观解析后转成 CGColor。
// 直接对动态色调用 .CGColor 只会得到“当前上下文”下的快照，无法随深浅模式切换，
// 因此自定义 layer 背景必须显式用目标 view 的 effectiveAppearance 解析。
static inline CGColorRef TVResolvedCGColor(NSColor *color, NSAppearance *appearance) {
    __block CGColorRef result = NULL;
    [appearance performAsCurrentDrawingAppearance:^{
        result = color.CGColor;
    }];
    return result;
}

#pragma mark - TVAuroraTheme

@implementation TVAuroraTheme

+ (instancetype)shared {
    static TVAuroraTheme *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[TVAuroraTheme alloc] init];
        if (@available(macOS 10.14, *)) {
            NSString *saved = [[NSUserDefaults standardUserDefaults] stringForKey:kTVBoxThemeModeKey];
            if (saved.length > 0) {
                instance->_mode = (TVThemeMode)saved.integerValue;
            }
        }
    });
    return instance;
}

- (void)setMode:(TVThemeMode)mode {
    _mode = mode;
    [[NSUserDefaults standardUserDefaults] setObject:[NSString stringWithFormat:@"%ld", (long)mode]
                                              forKey:kTVBoxThemeModeKey];
    [self applyMode];
    [[NSNotificationCenter defaultCenter] postNotificationName:TVAuroraThemeDidChangeNotification
                                                        object:self];
}

- (void)applyMode {
    if (@available(macOS 10.14, *)) {
        NSAppearance *appearance = nil;
        switch (_mode) {
            case TVThemeModeLight:
                appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
                break;
            case TVThemeModeDark:
                appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
                break;
            case TVThemeModeSystem:
            default:
                appearance = nil; // 跟随系统
                break;
        }
        [NSApp setAppearance:appearance];
    }
}

#pragma mark - Aurora 调色板

+ (NSColor *)coral      { return TVHexColor(0xFF7A5C, 1.0); }
+ (NSColor *)rose       { return TVHexColor(0xF04E86, 1.0); }
+ (NSColor *)violet     { return TVHexColor(0x8B5CF6, 1.0); }
+ (NSColor *)coralDeep  { return TVHexColor(0xE8552F, 1.0); }
+ (NSColor *)roseDeep   { return TVHexColor(0xD6336F, 1.0); }
+ (NSColor *)violetDeep { return TVHexColor(0x7A3FE0, 1.0); }
+ (NSColor *)accent     { return TVHexColor(0xE0457C, 1.0); }

#pragma mark - 语义色（动态）

+ (NSColor *)canvasColor {
    if (@available(macOS 10.14, *)) {
        return [NSColor colorWithName:@"tvbox.aurora.canvas"
                      dynamicProvider:^NSColor *(NSAppearance *appearance) {
            return [self isDarkAppearance:appearance]
                ? TVHexColor(0x181319, 1.0)   // 暖黑
                : TVHexColor(0xFAF3ED, 1.0);  // 暖白
        }];
    }
    return TVHexColor(0xFAF3ED, 1.0);
}

+ (NSColor *)cardFillColor {
    if (@available(macOS 10.14, *)) {
        return [NSColor colorWithName:@"tvbox.aurora.cardFill"
                      dynamicProvider:^NSColor *(NSAppearance *appearance) {
            return [self isDarkAppearance:appearance] ? TVWhiteAlpha(0.065) : TVWhiteAlpha(0.92);
        }];
    }
    return TVWhiteAlpha(0.92);
}

+ (NSColor *)borderColor {
    if (@available(macOS 10.14, *)) {
        return [NSColor colorWithName:@"tvbox.aurora.border"
                      dynamicProvider:^NSColor *(NSAppearance *appearance) {
            return [self isDarkAppearance:appearance] ? TVWhiteAlpha(0.12) : TVBlackAlpha(0.07);
        }];
    }
    return TVBlackAlpha(0.07);
}

+ (NSColor *)strongBorderColor {
    if (@available(macOS 10.14, *)) {
        return [NSColor colorWithName:@"tvbox.aurora.borderStrong"
                      dynamicProvider:^NSColor *(NSAppearance *appearance) {
            return [self isDarkAppearance:appearance] ? TVWhiteAlpha(0.22) : TVBlackAlpha(0.12);
        }];
    }
    return TVBlackAlpha(0.12);
}

+ (NSColor *)ambientCoral {
    if (@available(macOS 10.14, *)) {
        return [NSColor colorWithName:@"tvbox.aurora.ambientCoral"
                      dynamicProvider:^NSColor *(NSAppearance *appearance) {
            CGFloat alpha = [self isDarkAppearance:appearance] ? 0.16 : 0.09;
            return [[TVAuroraTheme coral] colorWithAlphaComponent:alpha];
        }];
    }
    return [[TVAuroraTheme coral] colorWithAlphaComponent:0.09];
}

+ (NSColor *)ambientViolet {
    if (@available(macOS 10.14, *)) {
        return [NSColor colorWithName:@"tvbox.aurora.ambientViolet"
                      dynamicProvider:^NSColor *(NSAppearance *appearance) {
            CGFloat alpha = [self isDarkAppearance:appearance] ? 0.12 : 0.055;
            return [[TVAuroraTheme violet] colorWithAlphaComponent:alpha];
        }];
    }
    return [[TVAuroraTheme violet] colorWithAlphaComponent:0.055];
}

#pragma mark - 工具

+ (BOOL)isDarkAppearance:(nullable NSAppearance *)appearance {
    if (@available(macOS 10.14, *)) {
        NSAppearance *effective = appearance ?: NSApp.effectiveAppearance;
        NSAppearanceName name = [effective bestMatchFromAppearancesWithNames:@[
            NSAppearanceNameAqua, NSAppearanceNameDarkAqua
        ]];
        return [name isEqualToString:NSAppearanceNameDarkAqua];
    }
    return NO;
}

+ (NSColor *)dynamicLight:(NSColor *)light dark:(NSColor *)dark {
    if (@available(macOS 10.14, *)) {
        return [NSColor colorWithName:@"tvbox.aurora.dynamic"
                      dynamicProvider:^NSColor *(NSAppearance *appearance) {
            return [self isDarkAppearance:appearance] ? dark : light;
        }];
    }
    return light;
}

+ (NSGradient *)brandGradient:(CGFloat)angle {
    const CGFloat locations[3] = {0.0, 0.5, 1.0};
    NSGradient *gradient = [[NSGradient alloc] initWithColors:@[[TVAuroraTheme coral],
                                                               [TVAuroraTheme rose],
                                                               [TVAuroraTheme violet]]
                                                 atLocations:locations
                                                 colorSpace:[NSColorSpace sRGBColorSpace]];
    return gradient;
}

+ (CAGradientLayer *)makeAmbientGradientLayer {
    CAGradientLayer *layer = [CAGradientLayer layer];
    layer.startPoint = CGPointMake(0.0, 1.0);   // 左上
    layer.endPoint   = CGPointMake(0.35, 0.0);  // 向下偏左扩散
    layer.locations  = @[@0.0, @0.55, @1.0];
    [layer setColors:@[(id)[TVAuroraTheme ambientCoral].CGColor,
                       (id)[TVAuroraTheme ambientViolet].CGColor,
                       (id)[NSColor clearColor].CGColor]];
    return layer;
}

@end

#pragma mark - TVCanvasView

@implementation TVCanvasView

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.wantsLayer = YES;
        [self tvUpdateCanvas];
    }
    return self;
}

- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    [self tvUpdateCanvas];
}

- (void)tvUpdateCanvas {
    self.layer.backgroundColor = TVResolvedCGColor([TVAuroraTheme canvasColor], self.effectiveAppearance);
}

@end

#pragma mark - TVAuroraAmbientView

@implementation TVAuroraAmbientView {
    CAGradientLayer *_ambient;
}

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.wantsLayer = YES;
        [self tvUpdateAmbient];
    }
    return self;
}

- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    [self tvUpdateAmbient];
}

- (void)tvUpdateAmbient {
    self.layer.backgroundColor = TVResolvedCGColor([TVAuroraTheme canvasColor], self.effectiveAppearance);
    if (!_ambient) {
        _ambient = [CAGradientLayer layer];
        _ambient.startPoint = CGPointMake(0.0, 1.0);
        _ambient.endPoint   = CGPointMake(0.4, 0.0);
        _ambient.locations  = @[@0.0, @0.55, @1.0];
        [self.layer addSublayer:_ambient];
    }
    _ambient.colors = @[(__bridge id)TVResolvedCGColor([TVAuroraTheme ambientCoral], self.effectiveAppearance),
                        (__bridge id)TVResolvedCGColor([TVAuroraTheme ambientViolet], self.effectiveAppearance),
                        (id)[NSColor clearColor].CGColor];
    [_ambient setNeedsDisplay];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _ambient.frame = self.bounds;
    [CATransaction commit];
}

- (void)layout {
    [super layout];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _ambient.frame = self.bounds;
    [CATransaction commit];
}

@end

#pragma mark - TVThemeOptionButton

// 为「主题外观」卡片按钮提供内部留白（默认 borderless 按钮内容会贴边）
@interface TVThemeOptionButtonCell : NSButtonCell
@property (nonatomic, assign) NSEdgeInsets contentInsets;
@end

@implementation TVThemeOptionButtonCell

- (NSRect)titleRectForBounds:(NSRect)rect {
    NSRect content = rect;
    content.origin.x += self.contentInsets.left;
    content.origin.y += self.contentInsets.bottom;
    content.size.width -= (self.contentInsets.left + self.contentInsets.right);
    content.size.height -= (self.contentInsets.top + self.contentInsets.bottom);
    return [super titleRectForBounds:content];
}

- (NSRect)imageRectForBounds:(NSRect)rect {
    NSRect content = rect;
    content.origin.x += self.contentInsets.left;
    content.origin.y += self.contentInsets.bottom;
    content.size.width -= (self.contentInsets.left + self.contentInsets.right);
    content.size.height -= (self.contentInsets.top + self.contentInsets.bottom);
    return [super imageRectForBounds:content];
}

@end

@implementation TVThemeOptionButton {
    NSView *_checkBadge;
}

+ (Class)cellClass {
    return [TVThemeOptionButtonCell class];
}

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.wantsLayer = YES;
        self.layer.cornerRadius = 12;
        self.layer.masksToBounds = NO;
        [self setButtonType:NSButtonTypeMomentaryPushIn];
        self.bordered = NO;
        self.imagePosition = NSImageLeading;
        ((TVThemeOptionButtonCell *)self.cell).contentInsets = NSEdgeInsetsMake(6, 14, 6, 14);

        // 勾选徽章（右上角）
        _checkBadge = [[NSView alloc] initWithFrame:NSZeroRect];
        _checkBadge.wantsLayer = YES;
        _checkBadge.layer.backgroundColor = [TVAuroraTheme accent].CGColor;
        _checkBadge.layer.cornerRadius = 9;
        _checkBadge.layer.borderWidth = 2;
        _checkBadge.layer.borderColor = TVWhiteAlpha(0.9).CGColor;
        _checkBadge.hidden = YES;
        [self addSubview:_checkBadge];

        NSImageView *checkView = [[NSImageView alloc] initWithFrame:NSZeroRect];
        checkView.translatesAutoresizingMaskIntoConstraints = NO;
        checkView.image = [NSImage imageWithSystemSymbolName:@"checkmark"
                                    accessibilityDescription:@"已选择"];
        NSImageSymbolConfiguration *cfg = [NSImageSymbolConfiguration
                                           configurationWithPointSize:8 weight:NSFontWeightBold];
        checkView.image = [checkView.image imageWithSymbolConfiguration:cfg];
        checkView.contentTintColor = [NSColor whiteColor];
        checkView.translatesAutoresizingMaskIntoConstraints = NO;
        [_checkBadge addSubview:checkView];

        [NSLayoutConstraint activateConstraints:@[
            [checkView.centerXAnchor constraintEqualToAnchor:_checkBadge.centerXAnchor],
            [checkView.centerYAnchor constraintEqualToAnchor:_checkBadge.centerYAnchor],
        ]];

        [self tvUpdateVisualState];
    }
    return self;
}

- (void)layout {
    [super layout];
    if (_checkBadge.superview == self) {
        CGFloat badgeSize = 18;
        _checkBadge.frame = NSMakeRect(self.bounds.size.width - badgeSize - 6,
                                       self.bounds.size.height - badgeSize - 6,
                                       badgeSize, badgeSize);
    }
}

- (void)setThemeSelected:(BOOL)themeSelected {
    _themeSelected = themeSelected;
    [self tvUpdateVisualState];
    [self setNeedsLayout:YES];
}

- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    [self tvUpdateVisualState];
}

- (void)tvUpdateVisualState {
    BOOL dark = [TVAuroraTheme isDarkAppearance:self.effectiveAppearance];
    if (_themeSelected) {
        self.layer.backgroundColor = TVResolvedCGColor([TVAuroraTheme cardFillColor], self.effectiveAppearance);
        self.layer.borderColor = [TVAuroraTheme accent].CGColor;
        self.layer.borderWidth = 1.5;
        self.layer.shadowColor = [TVAuroraTheme accent].CGColor;
        self.layer.shadowOpacity = dark ? 0.32 : 0.2;
        self.layer.shadowRadius = 10;
        self.layer.shadowOffset = CGSizeMake(0, 3);
        _checkBadge.hidden = NO;
    } else {
        self.layer.backgroundColor = TVResolvedCGColor([TVAuroraTheme cardFillColor], self.effectiveAppearance);
        self.layer.borderColor = TVResolvedCGColor([TVAuroraTheme borderColor], self.effectiveAppearance);
        self.layer.borderWidth = 1;
        self.layer.shadowColor = [NSColor blackColor].CGColor;
        self.layer.shadowOpacity = dark ? 0.30 : 0.08;
        self.layer.shadowRadius = 6;
        self.layer.shadowOffset = CGSizeMake(0, 2);
        _checkBadge.hidden = YES;
    }
    self.contentTintColor = _themeSelected ? [TVAuroraTheme accent]
                                           : (dark ? TVWhiteAlpha(0.85) : TVBlackAlpha(0.75));
    self.attributedTitle = [[NSAttributedString alloc]
        initWithString:self.title
            attributes:@{
                NSForegroundColorAttributeName: (_themeSelected
                    ? (dark ? TVWhiteAlpha(1.0) : [TVAuroraTheme roseDeep])
                    : (dark ? TVWhiteAlpha(0.88) : TVBlackAlpha(0.80))),
                NSFontAttributeName: [NSFont systemFontOfSize:13 weight:NSFontWeightMedium],
            }];
}

@end

#pragma mark - TVSidebarCellView

@implementation TVSidebarCellView {
    BOOL _auroraSelected;
}

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        self.wantsLayer = YES;
    }
    return self;
}

// 选中态渐变胶囊改在 drawRect: 内绘制：作为 cell 自身的绘制内容，
// 窗口失焦/重获焦点（Cmd+Tab）导致 layer 重建时也能随重绘恢复，
// 避免手动子 layer 在 layer 重建时丢失造成的「白色无背景」问题。
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    if (!_auroraSelected) return;

    NSRect capsule = NSInsetRect(self.bounds, 4, 2.5);
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:capsule xRadius:10 yRadius:10];

    BOOL dark = [TVAuroraTheme isDarkAppearance:self.effectiveAppearance];

    [NSGraphicsContext saveGraphicsState];
    NSShadow *glow = [[NSShadow alloc] init];
    glow.shadowColor = [[TVAuroraTheme accent] colorWithAlphaComponent:dark ? 0.35 : 0.22];
    glow.shadowBlurRadius = 7;
    glow.shadowOffset = NSMakeSize(0, -2);
    [glow set];

    const CGFloat locations[3] = {0.0, 0.55, 1.0};
    NSGradient *gradient = [[NSGradient alloc] initWithColors:@[[TVAuroraTheme coral],
                                                                [TVAuroraTheme rose],
                                                                [TVAuroraTheme violet]]
                                                 atLocations:locations
                                                  colorSpace:[NSColorSpace sRGBColorSpace]];
    [gradient drawInBezierPath:path angle:0];
    [NSGraphicsContext restoreGraphicsState];
}

- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    // 深浅模式切换后，图标与文字的系统语义色需要按新外观重新解析
    [self setAuroraSelected:_auroraSelected];
}

- (void)setBackgroundStyle:(NSBackgroundStyle)backgroundStyle {
    [super setBackgroundStyle:backgroundStyle];
    // NSTableCellView 会根据 backgroundStyle 重置 textField/imageView 颜色
    // （Normal 时重置为 labelColor，覆盖了 setAuroraSelected 设置的白字），
    // 这里在 super 之后重新应用 Aurora 选中态颜色，确保选中项文字保持白色。
    [self setAuroraSelected:_auroraSelected];
}

- (void)setAuroraSelected:(BOOL)selected {
    _auroraSelected = selected;
    self.needsDisplay = YES;
    NSColor *textColor;
    NSFont *font;
    NSColor *iconTint;
    if (selected) {
        // 选中：渐变胶囊光晕 + 白字白图标
        textColor = [NSColor whiteColor];
        font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
        iconTint = [NSColor whiteColor];
    } else {
        textColor = [NSColor labelColor];
        font = [NSFont systemFontOfSize:13 weight:NSFontWeightRegular];
        iconTint = [NSColor secondaryLabelColor];
    }
    // 同时设置 textColor（NSTextFieldCell 实际渲染依据）与 attributedStringValue
    // （显式前景色 + 字体），保证选中态切换后文字颜色/字重立即刷新。
    self.textField.textColor = textColor;
    self.textField.font = font;
    self.textField.attributedStringValue = [[NSAttributedString alloc]
        initWithString:self.textField.stringValue
            attributes:@{
                NSForegroundColorAttributeName: textColor,
                NSFontAttributeName: font,
            }];
    self.imageView.contentTintColor = iconTint;
    self.textField.needsDisplay = YES;
    self.imageView.needsDisplay = YES;
}

@end

#pragma mark - TVChipButton

@implementation TVChipButton {
    CAGradientLayer *_gradientLayer;
}

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.wantsLayer = YES;
        self.bordered = NO;
        _gradientLayer = [CAGradientLayer layer];
        _gradientLayer.startPoint = CGPointMake(0.0, 0.5);
        _gradientLayer.endPoint = CGPointMake(1.0, 0.5);
        _gradientLayer.locations = @[@0.0, @0.55, @1.0];
        _gradientLayer.hidden = YES;
        [self.layer addSublayer:_gradientLayer];
        [self tvUpdateVisualState];
    }
    return self;
}

- (void)setChipSelected:(BOOL)chipSelected {
    _chipSelected = chipSelected;
    [self tvUpdateVisualState];
}

- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    [self tvUpdateVisualState];
}

- (void)layout {
    [super layout];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _gradientLayer.frame = self.layer.bounds;
    _gradientLayer.cornerRadius = MIN(self.layer.bounds.size.height, 22) / 2.0;
    [CATransaction commit];
}

- (void)tvUpdateVisualState {
    BOOL dark = [TVAuroraTheme isDarkAppearance:self.effectiveAppearance];
    _gradientLayer.colors = @[(id)[TVAuroraTheme coral].CGColor,
                              (id)[TVAuroraTheme rose].CGColor,
                              (id)[TVAuroraTheme violet].CGColor];
    if (_chipSelected) {
        _gradientLayer.hidden = NO;
        self.layer.backgroundColor = [[NSColor clearColor] CGColor];
        self.layer.borderColor = TVWhiteAlpha(0.25).CGColor;
        self.layer.borderWidth = 1;
        self.layer.shadowColor = [TVAuroraTheme accent].CGColor;
        self.layer.shadowOpacity = dark ? 0.30 : 0.20;
        self.layer.shadowRadius = 6;
        self.layer.shadowOffset = CGSizeMake(0, 2);
        self.contentTintColor = [NSColor whiteColor];
        self.attributedTitle = [[NSAttributedString alloc]
            initWithString:self.title
                attributes:@{
                    NSForegroundColorAttributeName: [NSColor whiteColor],
                    NSFontAttributeName: [NSFont systemFontOfSize:self.font.pointSize
                                                           weight:NSFontWeightSemibold],
                }];
    } else {
        _gradientLayer.hidden = YES;
        self.layer.backgroundColor = (dark ? TVWhiteAlpha(0.08) : TVBlackAlpha(0.05)).CGColor;
        self.layer.borderColor = TVResolvedCGColor([TVAuroraTheme borderColor], self.effectiveAppearance);
        self.layer.borderWidth = 1;
        self.layer.shadowOpacity = 0;
        self.contentTintColor = dark ? TVWhiteAlpha(0.80) : TVBlackAlpha(0.65);
        self.attributedTitle = [[NSAttributedString alloc]
            initWithString:self.title
                attributes:@{
                    NSForegroundColorAttributeName: (dark ? TVWhiteAlpha(0.88) : TVBlackAlpha(0.78)),
                    NSFontAttributeName: [NSFont systemFontOfSize:self.font.pointSize
                                                           weight:NSFontWeightMedium],
                }];
    }
}

@end

#pragma mark - TVGradientButton

// 为品牌渐变主操作按钮提供图标+文字内部留白（borderless 按钮内容默认贴边无留白）
@interface TVGradientButtonCell : NSButtonCell
@property (nonatomic, assign) NSEdgeInsets contentInsets;
@end

@implementation TVGradientButtonCell

- (NSSize)cellSize {
    NSSize size = [super cellSize];
    size.width += self.contentInsets.left + self.contentInsets.right;
    size.height += self.contentInsets.top + self.contentInsets.bottom;
    return size;
}

- (NSSize)cellSizeForBounds:(NSRect)rect {
    NSSize size = [super cellSizeForBounds:rect];
    size.width += self.contentInsets.left + self.contentInsets.right;
    size.height += self.contentInsets.top + self.contentInsets.bottom;
    return size;
}

- (NSRect)titleRectForBounds:(NSRect)rect {
    NSRect content = rect;
    content.origin.x += self.contentInsets.left;
    content.origin.y += self.contentInsets.bottom;
    content.size.width -= (self.contentInsets.left + self.contentInsets.right);
    content.size.height -= (self.contentInsets.top + self.contentInsets.bottom);
    return [super titleRectForBounds:content];
}

- (NSRect)imageRectForBounds:(NSRect)rect {
    NSRect content = rect;
    content.origin.x += self.contentInsets.left;
    content.origin.y += self.contentInsets.bottom;
    content.size.width -= (self.contentInsets.left + self.contentInsets.right);
    content.size.height -= (self.contentInsets.top + self.contentInsets.bottom);
    return [super imageRectForBounds:content];
}

@end

@implementation TVGradientButton {
    CAGradientLayer *_gradientLayer;
}

+ (Class)cellClass {
    return [TVGradientButtonCell class];
}

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.wantsLayer = YES;
        self.bordered = NO;
        self.layer.cornerRadius = 8;
        self.layer.masksToBounds = NO;
        ((TVGradientButtonCell *)self.cell).contentInsets = NSEdgeInsetsMake(6, 16, 6, 16);

        _gradientLayer = [CAGradientLayer layer];
        _gradientLayer.startPoint = CGPointMake(0.0, 0.5);
        _gradientLayer.endPoint = CGPointMake(1.0, 0.5);
        _gradientLayer.locations = @[@0.0, @0.55, @1.0];
        _gradientLayer.colors = @[(id)[TVAuroraTheme coral].CGColor,
                                  (id)[TVAuroraTheme rose].CGColor,
                                  (id)[TVAuroraTheme violet].CGColor];
        _gradientLayer.cornerRadius = 8;
        [self.layer insertSublayer:_gradientLayer atIndex:0];

        self.layer.shadowColor = [TVAuroraTheme accent].CGColor;
        self.layer.shadowOpacity = 0.28;
        self.layer.shadowRadius = 7;
        self.layer.shadowOffset = CGSizeMake(0, 2);

        self.contentTintColor = [NSColor whiteColor];
        [self tvUpdateTitle];
    }
    return self;
}

- (void)setTitle:(NSString *)title {
    [super setTitle:title];
    [self tvUpdateTitle];
}

- (void)layout {
    [super layout];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _gradientLayer.frame = self.layer.bounds;
    [CATransaction commit];
}

- (void)tvUpdateTitle {
    self.attributedTitle = [[NSAttributedString alloc]
        initWithString:self.title
            attributes:@{
                NSForegroundColorAttributeName: [NSColor whiteColor],
                NSFontAttributeName: [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold],
            }];
}

@end