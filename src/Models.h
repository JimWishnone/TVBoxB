#import <Foundation/Foundation.h>

// 字符串解析工具函数：全局仅保留一份，供模型解析与配置解析公共使用。
static inline NSString * _Nonnull MMString(id _Nullable value) {
    if ([value isKindOfClass:[NSString class]]) return value;
    if ([value isKindOfClass:[NSNumber class]]) return [value stringValue];
    return @"";
}

static inline NSInteger MMInteger(id _Nullable value) {
    if ([value isKindOfClass:[NSNumber class]]) return [value integerValue];
    if ([value isKindOfClass:[NSString class]]) return [value integerValue];
    return 0;
}

static inline BOOL MMBool(id _Nullable value) {
    if ([value isKindOfClass:[NSNumber class]]) return [value boolValue];
    if ([value isKindOfClass:[NSString class]]) return [value boolValue];
    return NO;
}

// 对字符串做 FNV-1a 64 位哈希，用于生成缓存文件名（避免 URL 等长字符串中的特殊字符）。
static inline NSString * _Nonnull TVBoxHexHash(NSString * _Nonnull input) {
    unsigned long long hash = 1469598103934665603ULL;
    NSData *data = [input dataUsingEncoding:NSUTF8StringEncoding];
    const unsigned char *bytes = (const unsigned char *)data.bytes;
    for (NSUInteger i = 0; i < data.length; i++) {
        hash ^= bytes[i];
        hash *= 1099511628211ULL;
    }
    return [NSString stringWithFormat:@"%016llx", hash];
}

NS_ASSUME_NONNULL_BEGIN

@class TVSite;

// 视频分类
@interface TVCategory : NSObject
@property (nonatomic, assign) NSInteger typeId;
@property (nonatomic, assign) NSInteger typePid;
@property (nonatomic, copy) NSString *name;
+ (instancetype)categoryFromDictionary:(NSDictionary *)dict;
@end

// 单集播放地址
@interface TVEpisode : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *url;
@end

// 一条播放线路（播放源），包含多个剧集
@interface TVPlaySource : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, strong) NSArray<TVEpisode *> *episodes;
@end

// 点播视频条目
@interface TVVideo : NSObject
@property (nonatomic, assign) NSInteger vodId;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, assign) NSInteger typeId;
@property (nonatomic, copy) NSString *typeName;
@property (nonatomic, copy) NSString *remarks;
@property (nonatomic, copy) NSString *vodPic;
@property (nonatomic, copy) NSString *vodEn;
@property (nonatomic, copy) NSString *vodTime;
@property (nonatomic, copy) NSString *vodActor;
@property (nonatomic, copy) NSString *vodDirector;
@property (nonatomic, copy) NSString *vodContent;
@property (nonatomic, copy) NSString *vodPlayFrom;
@property (nonatomic, copy) NSString *vodPlayUrl;
// 跳过片头 / 片尾时间（单位：秒，0 表示不跳过），作用于该影片所有内容
@property (nonatomic, assign) NSTimeInterval skipIntroSeconds;
@property (nonatomic, assign) NSTimeInterval skipOutroSeconds;
// 该视频所属的数据源（搜索跨站点时记录来源）
@property (nonatomic, strong, nullable) TVSite *sourceSite;

+ (instancetype)videoFromDictionary:(NSDictionary *)dict;
- (NSArray<TVPlaySource *> *)playSources;
// 计算总集数（优先解析播放地址，其次从备注中提取）
- (NSInteger)totalEpisodeCount;
@end

// 点播站点（仅保留可直接访问的苹果 CMS 接口站，type == 1）
@interface TVSite : NSObject
@property (nonatomic, copy) NSString *key;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, assign) NSInteger type;
@property (nonatomic, copy) NSString *api;
@property (nonatomic, assign) BOOL searchable;
@property (nonatomic, assign) BOOL filterable;
@property (nonatomic, strong) NSArray<NSString *> *categories;
@end

// 直播源配置
@interface TVLiveSource : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, assign) NSInteger type;
@property (nonatomic, copy) NSString *url;
@property (nonatomic, assign) NSInteger playerType;
@property (nonatomic, copy) NSString *ua;
@property (nonatomic, copy) NSString *epg;
@property (nonatomic, copy) NSString *logo;
@end

// 直播线路（同一频道在不同“数据源+线路”下的播放地址）
@interface TVLiveLine : NSObject
@property (nonatomic, copy) NSString *sourceName; // 数据源名称
@property (nonatomic, copy) NSString *name;       // 完整线路名称（数据源 + 线路序号）
@property (nonatomic, copy) NSString *url;
@property (nonatomic, copy) NSString *sourceURL;  // 该线路所属数据源的地址（用于直播地址过期后重新拉取）
@end

// 直播节目单条目（EPG）
@interface TVLiveProgram : NSObject
@property (nonatomic, copy) NSString *title;     // 节目名称
@property (nonatomic, copy) NSString *startTime; // 开始时间（HH:mm）
@property (nonatomic, copy) NSString *endTime;   // 结束时间（HH:mm）
@end

// 直播频道
@interface TVLiveChannel : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *url;
@property (nonatomic, copy) NSString *group;
@property (nonatomic, copy) NSString *logo;
// 合并后的多线路（不同数据源为不同线路）
@property (nonatomic, strong) NSArray<TVLiveLine *> *lines;
// 该频道合并线路对应的数据源名称（去重后拼接，用于列表展示与排序）
@property (nonatomic, readonly) NSString *sourceNames;
// 该频道可用的节目单（nil 表示尚未检查，空数组表示无节目单）
@property (nonatomic, strong) NSArray<TVLiveProgram *> *programs;
@end

// 解析接口
@interface TVParse : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, assign) NSInteger type;
@property (nonatomic, copy) NSString *url;
@end

// 历史播放记录（点播或直播）
@interface TVHistoryItem : NSObject
@property (nonatomic, assign) BOOL isLive;                 // YES 直播，NO 点播
@property (nonatomic, copy) NSString *title;               // 名称（片名 / 频道名）
@property (nonatomic, copy) NSString *subtitle;            // 副标题（数据源 + 集数 / 分组等）
@property (nonatomic, copy) NSString *posterURL;           // 海报 / 频道图标
@property (nonatomic, copy) NSString *episodeName;         // 第几集名称（点播）
@property (nonatomic, assign) NSInteger sourceIndex;       // 播放源 / 线路索引
@property (nonatomic, assign) NSInteger episodeIndex;      // 集数索引
@property (nonatomic, assign) NSTimeInterval playbackTime; // 当时的播放时间（秒）
@property (nonatomic, strong) NSDate *date;                // 播放时间
@property (nonatomic, strong) NSDictionary *payload;       // 用于继续播放的完整数据

- (NSDictionary *)toDictionary;
+ (nullable instancetype)historyItemFromDictionary:(NSDictionary *)dict;
@end

// 收藏条目（点播或直播），支持在收藏夹中拖动排序
@interface TVFavoriteItem : NSObject
@property (nonatomic, assign) BOOL isLive;      // YES 直播，NO 点播
@property (nonatomic, copy) NSString *title;    // 名称（片名 / 频道名）
@property (nonatomic, copy) NSString *subtitle; // 副标题（数据源 / 分组等）
@property (nonatomic, copy) NSString *posterURL;// 海报 / 频道图标
@property (nonatomic, strong) NSDictionary *payload; // 用于重新播放的完整数据

- (NSDictionary *)toDictionary;
+ (nullable instancetype)favoriteItemFromDictionary:(NSDictionary *)dict;
@end

NS_ASSUME_NONNULL_END