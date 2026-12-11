// ============================================================================
//  十一 · 接着奏乐 —— 手机版
//  N11 节点：视觉重构「唱片内页」（Liner Notes）
//
//  把界面当成一张印出来的唱片说明书：字是主角，装饰归零。
//  设计依据（唯一真源）：`视觉预览/.impeccable.md`（Design Context）
//                    ＋ `视觉预览/N11-走查报告.md`（走查结论）
//
//  🔴 N11 的四条硬纪律（改这一版时不要破）：
//   1) 字号只有 5 级：13 / 17 / 23 / 30 / 40（`TS` 常量类）。禁止新增尺寸。
//   2) **零描边、零阴影**。层次只靠表面明度：#131110 → #1B1917 → #232120。
//      PopTheme 里 shadow / strokeStrong / 三个「潮玩浓度」开关字段**仍然存在
//      但已不读**——留着只为不改构造签名（迁移安全），新代码不要再用。
//   3) accent（赭石 #D4693C）只给「正在发生的事」：正在播放的行、播放键、
//      授予权限按钮。别处一律不用。
//   4) 圆角只有 4（封面/色块）/ 8（输入框、按钮）/ 999（圆钮）。
//
//  下面这段是历史坑位记录，仍然有效，改动时不要回退：
//  ------------------------------------------------------------------------
//  N7 节点：搜索（零依赖）
//
//  搜索**只是「视图过滤」** —— 不改 _songs、不重建播放队列：
//  点搜索结果播它自己，之后仍按全库循环（延续 N5 的「循环整库」）。
//  同轮并入两笔旧账：① 删掉「导入电脑版星星」的种子功能
//  （目标用户电脑上没有数据，产品不该预置开发者的私人数据）
//  ② _subtitle() 的「已评 N 首」改为**恒常显示**（零值时隐藏会把失败伪装成「功能没做」）。
//  视觉打磨留给 N8。
//
//  ⚠️ 已经踩过的坑，改动时不要回退（完整记录见 节点进度.md）：
//   1) 模型类名是 SongModel，不是 AudioModel（后者是插件内部基类，2.9.0 未导出）。
//   2) on_audio_query_android 1.1.0 在 AGP8 下缺 namespace、JVM 目标不一致，
//      且权限数组多要 READ_MEDIA_IMAGES / WRITE_EXTERNAL_STORAGE（会导致永远卡授权页）。
//      三处均由 CI 第 10 步打补丁修复，不要删那一步。
//   3) 插件的 querySongs() 不带 IS_MUSIC 过滤，铃声/提示音会一起捞出来 ——
//      本文件在 Dart 侧按 isMusic 过滤，并带兜底（滤完为空则退回全量，绝不给空白页）。
//   4) 分区存储下 MediaStore 的 _data 文件路径不保证可读 ——
//      建队列时逐首选源：content:// URI 优先，拿不到才退文件路径，见 _buildSources()。
//   5) 后台播放由 just_audio_background 接管，代价是三处配套改动，
//      缺任何一处都会「能装能开但通知栏不出现」：
//        · 本文件：main() 里 await JustAudioBackground.init() + 每个音源挂 MediaItem
//        · CI：manifest 注入 AudioService / MediaButtonReceiver 与 3 条权限
//        · CI：把 MainActivity 的父类换成 AudioServiceActivity（见 build-apk.yml 第 7 步）
//   6) 【N5 新增】两处「一改就出连锁 bug」的地方：
//        · 队列装上后播放器自己会切歌 —— 必须删掉 N3/N4 那个
//          「processingState==completed 就手动下一首」的监听，否则会连跳两首。
//        · 播放器构造必须显式给 maxSkipsOnError：它的默认值是 0，
//          意思是「一个坏文件就卡住」，整库队列里这很致命。
//      另：0.10.x 的新播放列表 API 是 setAudioSources(List<AudioSource>)；
//          ConcatenatingAudioSource 已在 0.10.0 废弃，不要走老路。
//   7) 【N6 新增】评分有两个「看着能用、其实会串」的陷阱：
//        · 键必须是**文件名（含扩展名）**，不是曲名、更不是自增序号 ——
//          曲名会被「取不到标签」的兜底值污染，序号会随排序变化而漂移。
//          用文件名还顺带让电脑版已打的星可以直接搬过来。
//        · 改排序会改变列表顺序，而 N5 的**队列顺序 = 列表顺序** →
//          排序一变就必须**作废并重建队列**，否则界面高亮会指到别的歌、
//          甚至播的还是旧顺序里那一首。
//   8) 【N6 新增】持久化用 `SharedPreferencesAsync`，**不要**用经典的
//      `SharedPreferences`（官方已标为 legacy 并建议新用户改用 Async 版）；
//      也**不要**直接 import sqflite —— 它只是别人的传递依赖，属隐式依赖。
//   9) 【N7 新增】🔴 列表代码**全程按下标工作**（itemBuilder 的 `i` 同时当
//      「列表下标」和「队列下标」用）。一加搜索过滤，「显示下标」就和
//      `_songs` 下标错位了 —— 后果是**点搜索结果会播一首完全不相干的歌，
//      而且不报错、不崩溃，只会静默播错**。
//      三处必须同时处理，缺一即错（实现见 _visList / _isPlaying / _realIndex）：
//        · itemBuilder：`_songs[i]` → `vis[i]`
//        · 高亮判断：**不能比下标**，改成比对象（fileName + uri）
//        · onTap：先把可见项映射回 `_songs` 的**真实下标**，再调 `_play`
//      另：`_visList()` 刻意**不缓存为 state**，每次从 (`_songs` 顺序 + `_searchText`)
//      纯函数算出 —— 否则切排序后会出现「列表变了、缓存没更新」的失同步。
//
//  标记串：SHIYI_PLAYER_N7 —— CI 会检查它，防止本文件被模板覆盖。
//
//  ------------------------------------------------------------------------
//  N11.4 节点：播放页「大黑胶」+ 列表页「转盘播放条」（视觉层重做）
//
//  设计依据（唯一真源）：`视觉预览/N11-设计规范.md` §8 / §12 / §12.1 / §12.2 /
//                    §13 / §14 ＋ `_交付/_播放页还原/`（play_v2_render.html、
//                    dock_play.html 与 播放页_v34_缩小.png / 列表页_B*.png）。
//  🔴 本轮只动视觉层与手势层，**播放逻辑一行没删**（just_audio 队列 / 评分持久化 /
//     睡眠定时 / 睡眠定时全部保留）。
//  两条硬差异（不要回退）：
//   1) 播放页**不设返回控件**（§13.2）——顶栏整条删除，返回只靠系统返回键/侧滑。
//   2) 播放页背景**不叠加任何空气光束/彩虹层**（§14.2）——一加就发白，
//      光只允许出现在物体表面，所以盘面直接用真实黑胶照片（掠射光自带）。
//  ⚠️ 本轮踩过/绕过的坑：
//   · 盘面照片的定位不能用 BoxFit —— BoxFit 只会「铺满/居中」，
//     没法把照片里的指定点（盘心）钉到屏幕上的指定点。必须
//     `Transform.scale(alignment: topLeft)` + `Positioned` 手算平移（见 _vinylScene）。
//   · 模式图标 / 星星 / 闹钟全部换 assets/icons 下的 PNG（srcIn 染色）：
//     Material 的 Icons.* 是实心套系，和定稿的「线性 + 圆润」不是一个家族（§7）。
//   · 底栏唱针的「暂停态」是**刚体旋转**（折角保留），不是把折臂掰直——
//     掰直在参考图里被明确否掉（§12）。
// ============================================================================
import 'dart:async';
import 'dart:convert';
import 'dart:io' show File; // N11.7：读内嵌歌词，只用到 File
import 'dart:math' as math; // N11.4：唱臂刚体旋转角 / 轻摆 sin / 盘面细纹圈数
import 'dart:typed_data' show Uint8List; // N11.7：歌词解析吃的是字节
import 'dart:ui' show FontFeature, ImageFilter; // N10 模糊背景 / N11 数字等宽

import 'package:flutter/services.dart' show rootBundle; // N11.2：读 assets 封面索引
import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, compute; // N11.7：compute 把读盘丢出主线程
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 版本号（和 pubspec 的 version 保持一致，方便截图验收时确认装的是哪一版）
String kBuild = 'v0.11.7 · N11.7';

/// N11.5：播放页封面的压暗矩阵 —— 设计稿 `.cover img` 三条 CSS filter 的合并。
/// brightness .62 → saturate .80 → contrast 1.06（顺序不可换：对比度必须最后作用）。
/// 直接写成 20 个数，省三层嵌套 ColorFiltered（每层都要一次全图采样）。
const List<double> kCoverGrade = <double>[
  0.5539, 0.0940, 0.0095, 0, -7.65, // R
  0.0280, 0.6197, 0.0095, 0, -7.65, // G
  0.0280, 0.0940, 0.5352, 0, -7.65, // B
  0, 0, 0, 1, 0, // A
];

/// N11.5：列表底部诊断串的开关。
/// 十一 2026-12-10 明确「删掉这段文本」—— 它把列表截出一条黑带（第 4 条反馈）。
/// 但扫描统计是排障唯一的取证口（N6 踩过「零值即消失 = 像功能没做出来」），
/// 所以只关显示、不删计算：复看时把这里改 true，一行就回来。
const bool kShowDiag = false;

// ===== 主题系统 =====
// N11「唱片内页」：把界面当成一张印出来的唱片说明书 —— 字是主角，装饰归零。
// 依据全在 `视觉预览/.impeccable.md`（Design Context，唯一真源）+ 走查报告。
//
// 🔴 N8/N9 那套「潮玩浓度」开关（奶油勾边 / 硬投影 / 贴纸星星）在本节点**全体退场**：
//    字段留着只为免改构造签名（迁移安全），代码里**不再读取**。
//    新增界面元素时也不要再用它们 —— 零描边、零阴影是 N11 的硬纪律。
//
// 三条硬纪律：层次靠表面明度（#131110 → #1B1917 → #232120）/ 中性色带暖偏 /
//             accent 只占 10%，只给「正在发生的事」。
// 对比度（对 ink #131110）：正文 #EDE6DA ≈15:1 / 次要 #A69C8E ≈7.0:1 /
//            弱化 #7C7367 ≈3.9:1（只用于非必要信息）/ 赭石 #D4693C ≈5.4:1（可作文字）。
// ⚠️ 均为公式估算，不是实测 —— 真机上若弱化色（时长/序号）看着发虚，再往上提一档。
class PopTheme {
  const PopTheme(this.id, this.ink, this.inset, this.panel, this.raised,
      this.shadow, this.line, this.strokeStrong, this.text, this.muted,
      this.textLow, this.accent, this.accentDeep, this.accentSoft, this.blue,
      this.starOff, this.strongStrokeOnPanels, this.shadowOnPressables,
      this.stickerStars);

  final String id; // 'pop70' | 'pop30'（持久化与相等性判断都用它）
  final Color ink, inset, panel, raised, shadow, line, strokeStrong;
  final Color text, muted, textLow, accent, accentDeep, accentSoft, blue, starOff;
  // —— 浓度开关（两个主题的真正差别在这里，不在色值）——
  final bool strongStrokeOnPanels; // 面板/搜索框是否用奶油勾边强调
  final bool shadowOnPressables; // 可按压元素是否都带硬投影
  final bool stickerStars; // 点亮的星是否贴纸式歪斜

  String get label => id == 'pop70' ? '唱片内页' : '唱片内页（备用皮肤）';

  // N11：极深暖墨 + 米白 + 一处赭石。
  //
  // 为什么 pop30 也填同一套值：主题 id 是持久化在手机里的，老值可能是 'pop30'。
  // 若只改 pop70，存了 'pop30' 的手机会打开旧皮肤 —— 那是迁移事故。
  // 两个实例同值 ⇒ 无论持久化值是哪个，打开都是新皮肤，零迁移成本。
  static const PopTheme pop70 = PopTheme(
    'pop70',
    Color(0xFF131110), // ink   页底
    Color(0xFF0D0C0B), // inset 凹陷（进度轨）
    Color(0xFF1B1917), // panel s1 面板 / 播放条 / 正在播放行
    Color(0xFF232120), // raised s2 抬升
    Color(0xFF000000), // shadow      —— N11 起不读（零阴影）
    Color(0xFF2E2A26), // line   分隔
    Color(0xFF2E2A26), // strokeStrong—— N11 起不读（零描边）
    Color(0xFFEDE6DA), // text   主文字
    Color(0xFFA69C8E), // muted  次文字
    Color(0xFF7C7367), // textLow 弱文字（仅非必要信息）
    Color(0xFFD4693C), // accent 赭石
    Color(0xFFB4552C), // accentDeep 按下态
    Color(0xFFE9A277), // accentSoft 正在播放的曲名
    Color(0xFFD4693C), // blue  —— 旧「聚焦蓝」退场，指向 accent
    Color(0xFF4A4238), // starOff 未点亮的星
    false, false, false,
  );

  // 同 pop70（见上：预留第二套皮肤，先填同值保证迁移安全）
  static const PopTheme pop30 = PopTheme(
    'pop30',
    Color(0xFF131110), Color(0xFF0D0C0B), Color(0xFF1B1917),
    Color(0xFF232120), Color(0xFF000000), Color(0xFF2E2A26),
    Color(0xFF2E2A26), Color(0xFFEDE6DA), Color(0xFFA69C8E),
    Color(0xFF7C7367), Color(0xFFD4693C), Color(0xFFB4552C),
    Color(0xFFE9A277), Color(0xFFD4693C), Color(0xFF4A4238),
    false, false, false,
  );

  @override
  bool operator ==(Object other) => other is PopTheme && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// 把当前皮肤下发给整个组件树；widget 里 `PopThemeScope.of(context)` 取用。
class PopThemeScope extends InheritedWidget {
  const PopThemeScope({super.key, required this.theme, required super.child});

  final PopTheme theme;

  // ⚠️ 绝不用 `!` 断言：一旦某处路由/弹层不在作用域内，断言会抛异常，
  //    build 失败 ⇒ release 包里错误页不绘制 ⇒ 露出安卓白底 = 用户看到的「白画面」。
  //   取不到就退回默认皮肤，最坏只是配色不对，绝不再白屏。
  static PopTheme of(BuildContext c) {
    final PopThemeScope? scope =
        c.dependOnInheritedWidgetOfExactType<PopThemeScope>();
    return scope?.theme ?? PopTheme.pop70;
  }

  @override
  bool updateShouldNotify(PopThemeScope oldWidget) =>
      oldWidget.theme != theme;
}

/// ThemeData 只承载 Material 组件需要的部分；皮肤本体走 PopThemeScope。
ThemeData buildAppTheme(PopTheme t) => ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: t.ink,
      colorScheme: ColorScheme.dark(
        primary: t.accent,
        surface: t.panel,
        onSurface: t.text,
      ),
    );

// N11：SpaceGrotesk 的 `kNumFont` 常量已删 —— 那个字体只有 700 粗，
// 用在时长上会比 w600 的曲名还重（N10 自己已经踩过一次）。数字改用系统字 +
// tabular 等宽（FontFeature.tabularFigures），对齐不跳且不抢戏。
// 字体文件仍留在 assets 里（pubspec 未动，零构建风险）；下一轮若确认不用可一并摘掉。

/// N11：字号系统 —— **只有 5 级，比例 ≈1.33**。
///
/// 为什么做成常量类而不是散写数字：N10 前后一共用了 11 / 11.5 / 12 / 12.5 /
/// 13 / 13.5 / 14 / 14.5 / 15.5 / 21 / 22 / 28 十几个挤在一起的尺寸，
/// `impeccable` 把这种状态定性为 **muddy hierarchy（泥浆式层级）**。
/// 写进常量，让「加一个新字号」变成一个需要改这里才能做到的动作 ——
/// 规则靠代码执行，不靠记性。
class TS {
  const TS._();
  static const double xs = 13; // 歌手 / 时长 / 元信息 / 状态页正文
  static const double num = 14; // 数字（时长/时间码）—— 走 Manrope，比 xs 大一档
  static const double base = 17; // 列表曲名（主角）/ 搜索框
  static const double md = 23; // 区块标题 / 状态页标题
  static const double lg = 30; // 页面标题
  static const double xl = 40; // 播放页大曲名
}

/// N11.4 字体分工 —— 规范见 视觉预览/N11-设计规范.md §2。
///
/// **标题类一律思源宋体 Bold**，**小字一律系统思源黑体 Regular**（安卓默认就是它，
/// 不打包），**数字一律 Manrope Light + tabular**。
///
/// 为什么标题必须单独打包：安卓系统里没有可用的中文衬线体（`serif` 在多数 ROM
/// 上回落到黑体），而这一版的视觉身份就压在「宋体标题 + 黑体小字」的对比上。
class FT {
  const FT._();
  static const String serif = 'SourceHanSerif';
  static const String num = 'Manrope';
}

/// N11 的开关：播放页右侧那半个黑胶唱片。
///
/// 默认 **false（不显示）**。依据 `视觉预览/.impeccable.md` 的参考图校正：
/// 品类里 9/15 张用唱机，但全是写实 3D 资产；我用 CustomPaint 画同心圆同台
/// = 自曝其短，且母题已被占，更关键的是它**不解决「75% 的歌没封面」**这个核心问题。
/// 改成一行常量而不是直接删代码：十一若在真机上看完仍想要，改 true 即可回滚。
const bool kShowVinyl = false;

// ---- 安全取值工具 ----
// 插件字段的可空性在不同版本间会变（String / String? / bool?），
// 统一走 dynamic 取值 + 兜底，避免「插件某字段是不是可空」这种差异把构建搞崩。
String _txt(dynamic v) => v == null ? '' : v.toString();

int _intOf(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return 0;
}

/// 把毫秒格式化成 m:ss（媒体库的 DURATION 单位是毫秒）
String _mmss(dynamic raw) {
  final int ms = _intOf(raw);
  if (ms <= 0) return '--:--';
  final int total = ms ~/ 1000;
  final int m = total ~/ 60;
  final int s = total % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

/// 自己写 hash，不用 `String.hashCode` —— 保证跨版本、跨运行都稳定：
/// 同一首歌在任何手机上永远拿到同一个颜色、同一个编号，不会今天棕明天绿。
int _hash(String s) {
  int h = 0;
  for (int i = 0; i < s.length; i++) {
    h = (h * 31 + s.codeUnitAt(i)) & 0x7fffffff;
  }
  return h;
}

/// 没有内嵌封面时的生成色：色相锁 18°–62°（暖色域）、彩度 22–30%、明度 26–32%。
///
/// 为什么不用「6 个挑过的固定色」：110 首里 75% 没封面，固定 6 色必然大面积重复，
/// 列表会变成一片同色块。锁死色域的生成色既能互相区分，又不会跳出整体调性
/// （impeccable："As you move toward white or black, reduce chroma"）。
Color _coverColor(_Song m) {
  final int h = _hash(m.fileName.isEmpty ? m.title : m.fileName);
  final double hue = 18 + (h % 45).toDouble(); // 18–62
  final double sat = 0.22 + ((h >> 5) % 9) / 100.0; // 22–30%
  final double lit = 0.26 + ((h >> 9) % 7) / 100.0; // 26–32%
  return HSLColor.fromAHSL(1, hue, sat, lit).toColor();
}

/// 首字：中文/日文取 1 个字，拉丁字母取 2 个（"Te" 比 "T" 好认）。
/// ⚠️ 不用 `substring(0,1)` —— 遇到 emoji 或组合字符会切出半个字符（渲染成方框）。
String _firstChar(String t) {
  final String s = t.trim();
  if (s.isEmpty) return '?';
  final bool latin = RegExp(r'^[A-Za-z]').hasMatch(s);
  final List<int> runes = s.runes.toList();
  return String.fromCharCodes(runes.take(latin ? 2 : 1));
}

/// N11.2：随包封面的路径。查不到返回 null（调用方回落原逻辑）。
///
/// 键 = 文件名（含扩展名）的 hash —— 与 assets 里图片的文件名同源，
/// 由 `_tools` 侧的脚本用同一套算法（h*31 + codeUnit，& 0x7fffffff）生成。
/// 不用 md5 是为了**零新依赖**：这个 hash 本来就在文件里，两处复用同一个。
String? coverAssetOf(_Song m, Map<String, String> index) {
  if (index.isEmpty || m.fileName.isEmpty) return null;
  // 快路径：文件名 hash 直接命中
  final String k = _hash(m.fileName).toRadixString(16);
  if (index.containsKey(k)) return 'assets/covers/$k.jpg';
  // 兜底：手机端的 DISPLAY_NAME 未必和电脑上的文件名逐字一致
  //（大小写、空格、括号、全角半角都可能被系统或传输工具改过）。
  // 归一化后逐条比一次 —— 49 条 × 110 首，一次构建跑一遍，代价可以忽略。
  final String n = _normName(m.fileName);
  if (n.isEmpty) return null;
  final String nNoExt = _stripExt(n);
  for (final MapEntry<String, String> e in index.entries) {
    final String c = _normName(e.value);
    if (c == n) return 'assets/covers/${e.key}.jpg';
    // 再退一步：忽略扩展名。手机端 DISPLAY_NAME 丢扩展名 / 换大小写都不罕见。
    if (_stripExt(c) == nNoExt) return 'assets/covers/${e.key}.jpg';
  }
  return null;
}

/// 去掉归一化后末尾的扩展名（flac/mp3/m4a/wav…）。已经归一化成小写纯字母数字，
/// 所以只要判断结尾是否像扩展名即可 —— 不做真解析，避免过度设计。
String _stripExt(String s) {
  for (final String e in const <String>['flac', 'mp3', 'm4a', 'wav', 'ogg', 'aac']) {
    if (s.length > e.length + 2 && s.endsWith(e)) {
      return s.substring(0, s.length - e.length);
    }
  }
  return s;
}

/// 文件名归一化：只留字母数字和 CJK/假名，全部小写。
/// 目的是让「手机上的名字」和「电脑上的名字」在比较时忽略标点与大小写差异。
String _normName(String s) {
  final String low = s.toLowerCase();
  final StringBuffer sb = StringBuffer();
  for (final int r in low.runes) {
    final bool keep = (r >= 0x30 && r <= 0x39) || // 0-9
        (r >= 0x61 && r <= 0x7a) || // a-z
        (r >= 0x4e00 && r <= 0x9fff) || // 中日韩统一表意
        (r >= 0x3040 && r <= 0x30ff) || // 平假名/片假名
        (r >= 0xac00 && r <= 0xd7af); // 韩文
    if (keep) sb.writeCharCode(r);
  }
  return sb.toString();
}

/// 界面只吃这个类 —— 插件对象一律在加载阶段就被拆成纯字符串，
/// 这样界面层永远不会因为插件字段为 null 而崩。
class _Song {
  _Song(this.title, this.artist, this.dur, this.durMs, this.isMusic, this.uri,
      this.data, this.fileName, this.id);
  final String title;
  final String artist;
  final String dur; // 已格式化好的 m:ss（列表右侧显示用）
  final int durMs; // 原始毫秒（N4：交给通知栏当进度条总长用）
  final bool isMusic;
  final String uri; // content://media/external/audio/media/<id>
  final String data; // 真实文件路径（降级用）
  // N6：评分键 —— 文件名（含扩展名）。
  // 选它的三个理由：① 与电脑版 ratings.json 同构，评分可直接搬过来
  // ② 不受「曲名取不到标签」的兜底值影响 ③ 不随排序变化而漂移
  final String fileName;

  // N10：MediaStore 的歌曲 id —— **唯一的用途是取专辑封面**
  //      （QueryArtworkWidget 的 id 参数是必填 int，没有它就取不到封面）。
  // ⚠️ 绝不拿它当持久化键：id 由系统分配，重新扫描后可能变，
  //    用它存评分会漂移 —— 评分键永远是上面的 fileName。
  final int id;
}

// ============================================================================
//  N11.7：内嵌歌词（纯 Dart 解析，零新依赖）
//
//  十一 2026-12-11 定：「歌曲自带有就展示，没有就展示诗经（蒹葭）」。
//  ⇒ 不联网、不建歌词库，只读音频文件里已经有的歌词。
//  ⇒ 为什么不用在线接口：本包没有 INTERNET 权限，这是零联网底线。
//
//  格式覆盖（曲库实测 = 72 flac + 38 mp3，就这两种）：
//    FLAC → VORBIS_COMMENT(type 4) 里找 LYRICS / UNSYNCEDLYRICS
//    MP3  → ID3v2.3/2.4 的 USLT，以及 TXXX:LYRICS
//  读法：只读文件头 1MB 到 isolate 里解析 —— 大 flac 几十 MB，整读会卡 UI。
// ============================================================================

/// 一行歌词。`ms < 0` = 这段没有时间轴（整段静态展示，比如诗经兜底）。
class _Lyric {
  const _Lyric(this.ms, this.text);
  final int ms;
  final String text;
}

/// 十一 2026-12-11 定的兜底词。为什么不用「暂无歌词」：
/// 三版横滑里一张空白页看着像故障；一句先秦的诗既填满版面、又不假装在讲这首歌，
/// 而且它天然没有时间轴 —— 不会被误认成「歌词没对上」。
const String kLyricFallbackSource = '《诗经 · 秦风》';
/// 十一 2026-12-11 追加：**一句一行，像歌词**，不要整段堆叠。
/// 所以按四字句拆行，两章之间用一个空行分节（空行在 _lyricRow 里排成 12dp 的呼吸）。
const String kLyricFallbackText = '蒹葭苍苍\n白露为霜\n所谓伊人\n在水一方\n'
    '\n'
    '溯洄从之\n道阻且长\n溯游从之\n宛在水中央\n'
    '\n'
    '蒹葭萋萋\n白露未晞\n所谓伊人\n在水之湄\n'
    '\n'
    '溯洄从之\n道阻且跻\n溯游从之\n宛在水中坻\n'
    '\n'
    '蒹葭采采\n白露未已\n所谓伊人\n在水之涘\n'
    '\n'
    '溯洄从之\n道阻且右\n溯游从之\n宛在水中沚';

/// isolate 里跑：只把前 1MB 拉回来。读不到就 null（权限/文件没了都不算错）。
Uint8List? _readLyricsHead(String path) {
  try {
    final File f = File(path);
    if (!f.existsSync()) return null;
    final int n = f.lengthSync();
    final int cap = n < (1 << 20) ? n : (1 << 20);
    final raf = f.openSync();
    try {
      return raf.readSync(cap);
    } finally {
      raf.closeSync();
    }
  } catch (_) {
    return null;
  }
}

int _le32(Uint8List b, int p) =>
    b[p] | (b[p + 1] << 8) | (b[p + 2] << 16) | (b[p + 3] << 24);

/// FLAC：fLaC + 元数据块链，type 4 = VORBIS_COMMENT。
List<_Lyric>? _parseFlacLyrics(Uint8List b) {
  if (b.length < 8) return null;
  if (!(b[0] == 0x66 && b[1] == 0x4C && b[2] == 0x61 && b[3] == 0x43)) return null;
  int p = 4;
  while (p + 4 <= b.length) {
    final int h = b[p];
    final bool last = (h & 0x80) != 0;
    final int type = h & 0x7F;
    final int size = (b[p + 1] << 16) | (b[p + 2] << 8) | b[p + 3];
    final int body = p + 4;
    if (body + size > b.length) return null;
    if (type == 4) return _parseVorbisComment(b, body, size);
    if (last) break;
    p = body + size;
  }
  return null;
}

List<_Lyric>? _parseVorbisComment(Uint8List b, int off, int len) {
  final int end = off + len;
  int p = off;
  if (p + 4 > end) return null;
  final int vlen = _le32(b, p);
  p += 4 + vlen; // vendor 字符串跳过
  if (p + 4 > end) return null;
  final int cnt = _le32(b, p);
  p += 4;
  for (int i = 0; i < cnt && p + 4 <= end; i++) {
    final int l = _le32(b, p);
    p += 4;
    if (l <= 0 || p + l > end) break;
    final String kv = utf8.decode(b.sublist(p, p + l), allowMalformed: true);
    p += l;
    final int eq = kv.indexOf('=');
    if (eq <= 0) continue;
    final String k = kv.substring(0, eq).toUpperCase();
    if (k == 'LYRICS' ||
        k == 'UNSYNCEDLYRICS' ||
        k == 'UNSYNCHRONIZEDLYRICS' ||
        k == 'SYNCEDLYRICS') {
      final List<_Lyric>? r = _parseLyricText(kv.substring(eq + 1));
      if (r != null) return r;
    }
  }
  return null;
}

/// MP3：ID3v2.3 / 2.4。USLT（无同步歌词）与 TXXX(desc=LYRICS) 都收。
List<_Lyric>? _parseId3Lyrics(Uint8List b) {
  if (b.length < 10) return null;
  if (!(b[0] == 0x49 && b[1] == 0x44 && b[2] == 0x33)) return null;
  final int ver = b[3];
  final int flag = b[5];
  if ((flag & 0x80) != 0) return null; // unsynchronisation：罕见，直接放弃而不是解错
  final int size = ((b[6] & 0x7F) << 21) |
      ((b[7] & 0x7F) << 14) |
      ((b[8] & 0x7F) << 7) |
      (b[9] & 0x7F);
  int p = 10;
  final int end = math.min(10 + size, b.length);
  while (p + 10 <= end) {
    final String id = String.fromCharCodes(b.sublist(p, p + 4));
    if (id.codeUnitAt(0) == 0) break; // 填充区
    final int fsz = ver >= 4
        ? ((b[p + 4] & 0x7F) << 21) |
            ((b[p + 5] & 0x7F) << 14) |
            ((b[p + 6] & 0x7F) << 7) |
            (b[p + 7] & 0x7F)
        : ((b[p + 4] << 24) | (b[p + 5] << 16) | (b[p + 6] << 8) | b[p + 7]);
    final int body = p + 10;
    if (fsz <= 0 || body + fsz > end) break;
    if (id == 'USLT') {
      final String? s = _id3String(b, body, fsz, skip: 4); // enc + lang
      final List<_Lyric>? r = s == null ? null : _parseLyricText(s);
      if (r != null) return r;
    } else if (id == 'TXXX') {
      final String? s = _id3String(b, body, fsz, skip: 1, descKey: 'LYRIC');
      final List<_Lyric>? r = s == null ? null : _parseLyricText(s);
      if (r != null) return r;
    }
    p = body + fsz;
  }
  return null;
}

/// ID3 文本帧解码：enc(1B) + [desc\0] + 正文。
/// `descKey` 非空时校验描述的归一化结果是否**包含**该关键词（TXXX 用）。
String? _id3String(Uint8List b, int off, int fsz, {int skip = 0, String? descKey}) {
  if (fsz <= skip) return null;
  final int enc = b[off];
  int p = off + skip;
  final int end = off + fsz;
  if (enc == 1 || enc == 2) {
    // UTF-16：可能带 BOM，也可能不带；单词节序靠 BOM 判，没 BOM 按 BE
    p = _skipTerminated16(b, p, end);
  } else {
    p = _skipTerminated8(b, p, end);
  }
  if (descKey != null) {
    // 描述本身要读出来判断是不是歌词帧
    int q = off + skip;
    final int descStart = q;
    q = (enc == 1 || enc == 2)
        ? _skipTerminated16(b, q, end)
        : _skipTerminated8(b, q, end);
    final String desc =
        _decodeId3Text(b, descStart, q, enc).toUpperCase();
    if (!desc.contains(descKey)) return null;
    p = q;
  }
  if (p >= end) return null;
  return _decodeId3Text(b, p, end, enc);
}

int _skipTerminated8(Uint8List b, int p, int end) {
  while (p < end && b[p] != 0) {
    p++;
  }
  return p + 1 <= end ? p + 1 : p;
}

int _skipTerminated16(Uint8List b, int p, int end) {
  while (p + 1 < end) {
    if (b[p] == 0 && b[p + 1] == 0) return p + 2 <= end ? p + 2 : p;
    p += 2;
  }
  return p;
}

String _decodeId3Text(Uint8List b, int from, int to, int enc) {
  if (to <= from) return '';
  final Uint8List s = b.sublist(from, to);
  try {
    if (enc == 1 || enc == 2) {
      bool be = enc == 2;
      int start = 0;
      if (s.length >= 2 && s[0] == 0xFF && s[1] == 0xFE) {
        be = false;
        start = 2;
      } else if (s.length >= 2 && s[0] == 0xFE && s[1] == 0xFF) {
        be = true;
        start = 2;
      }
      final List<int> units = <int>[];
      for (int i = start; i + 1 < s.length; i += 2) {
        units.add(be ? (s[i] << 8) | s[i + 1] : (s[i + 1] << 8) | s[i]);
      }
      return String.fromCharCodes(units).replaceAll('\u0000', '').trim();
    }
    if (enc == 3) {
      return utf8.decode(s, allowMalformed: true).replaceAll('\u0000', '').trim();
    }
    return latin1.decode(s).replaceAll('\u0000', '').trim();
  } catch (_) {
    return '';
  }
}

/// 歌词正文 → 行。带 `[mm:ss.xx]` 标签的按时间轴；不带就整段静态。
List<_Lyric>? _parseLyricText(String raw) {
  if (raw.trim().isEmpty) return null;
  final String text = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final RegExp tag = RegExp(r'\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]');
  final List<_Lyric> out = <_Lyric>[];
  bool timed = false;
  for (final String line in text.split('\n')) {
    final Iterable<RegExpMatch> ms = tag.allMatches(line);
    if (ms.isEmpty) continue;
    timed = true;
    final String body = line.replaceAll(tag, '').trim();
    for (final RegExpMatch m in ms) {
      final int mm = int.parse(m.group(1)!);
      final int ss = int.parse(m.group(2)!);
      final String? fr = m.group(3);
      int frac = 0;
      if (fr != null) {
        final int v = int.parse(fr);
        frac = fr.length == 1 ? v * 100 : (fr.length == 2 ? v * 10 : v);
      }
      out.add(_Lyric((mm * 60 + ss) * 1000 + frac, body));
    }
  }
  if (timed) {
    out.sort((_Lyric a, _Lyric b) => a.ms - b.ms);
    final List<_Lyric> kept =
        out.where((_Lyric e) => e.text.isNotEmpty).toList();
    return kept.isEmpty ? null : kept;
  }
  final List<String> plain = text
      .split('\n')
      .map((String e) => e.trim())
      .where((String e) => e.isNotEmpty)
      .toList();
  if (plain.isEmpty) return null;
  return plain.map((String e) => _Lyric(-1, e)).toList();
}

/// 兜底：蒹葭（无时间轴）。
List<_Lyric> _fallbackLyrics() => kLyricFallbackText
    .split('\n')
    .map((String e) => _Lyric(-1, e))
    .toList();

/// 播放模式三档（十一 2026-12-03 追加：「随机 / 顺序 / 单曲循环」）。
///
/// just_audio 没有「模式」这个概念，只有两个开关 —— shuffle 和 loop。
/// 三档就是这两个开关的三个组合：
///   顺序 = shuffle off + loop all   （整库循环，N5 拍板的「循环整库」）
///   随机 = shuffle on  + loop all
///   单曲 = shuffle off + loop one
/// 为什么不给「随机 + 单曲」：单曲循环时随机没有意义（永远播同一首），
/// 放出来只会让人以为坏了。
enum _PlayMode { sequence, shuffle, single }

extension _PlayModeX on _PlayMode {
  String get label {
    switch (this) {
      case _PlayMode.shuffle:
        return '随机播放';
      case _PlayMode.single:
        return '单曲循环';
      default:
        return '顺序播放';
    }
  }

  IconData get icon {
    switch (this) {
      case _PlayMode.shuffle:
        return Icons.shuffle;
      case _PlayMode.single:
        return Icons.repeat_one;
      default:
        return Icons.repeat;
    }
  }

  /// N11.4：模式图标改走 assets/icons 的线性 PNG（与闹钟/星同族，§7）。
  /// 上面的 IconData 只留给旧代码/回滚用，新界面一律 `_assetIcon(iconAsset)`——
  /// Material 的 Icons.repeat 是实心套系，混进线性家族一眼就穿帮。
  String get iconAsset {
    switch (this) {
      case _PlayMode.shuffle:
        return 'shuffle';
      case _PlayMode.single:
        return 'repeat_one';
      default:
        return 'repeat';
    }
  }

  bool get shuffleOn => this == _PlayMode.shuffle;

  LoopMode get loop => this == _PlayMode.single ? LoopMode.one : LoopMode.all;

  _PlayMode get next => _PlayMode.values[(index + 1) % _PlayMode.values.length];
}

Future<void> main() async {
  // N4：后台播放的前提 —— 先把音频会话挂到系统媒体会话上。
  // ⚠️ 必须 await 完成后再 runApp，否则第一首歌可能来不及挂上通知栏。
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.shiyi.shiyi_player.channel.audio',
    androidNotificationChannelName: '接着奏乐 · 播放控制',
    // 播放时通知不可被划掉（避免误划导致「音乐还在响但控制入口没了」）
    androidNotificationOngoing: true,
  );
  runApp(const ShiyiPlayerApp());
}

/// 根组件：持有当前主题 id，切换时整树重建。
/// 主题选择持久化在 SharedPreferencesAsync（与评分同一套存储）。
class ShiyiPlayerApp extends StatefulWidget {
  const ShiyiPlayerApp({super.key});

  @override
  State<ShiyiPlayerApp> createState() => _ShiyiPlayerAppState();
}

class _ShiyiPlayerAppState extends State<ShiyiPlayerApp> {
  static const String _kThemeKey = 'shiyi_player_theme';

  String _themeId = 'pop70'; // 默认 = 一期交付的「玩具总动员」

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    String? saved;
    try {
      saved = await SharedPreferencesAsync().getString(_kThemeKey);
    } catch (e) {
      saved = null; // 读不出来就用默认主题，绝不让 App 起不来
    }
    if (!mounted) return;
    if (saved == 'pop30' || saved == 'pop70') {
      setState(() {
        _themeId = saved!;
      });
    }
  }

  Future<void> _toggleTheme() async {
    final String next = _themeId == 'pop70' ? 'pop30' : 'pop70';
    setState(() {
      _themeId = next;
    });
    try {
      await SharedPreferencesAsync().setString(_kThemeKey, next);
    } catch (e) {
      // 存盘失败只影响「下次启动回到默认」，本次切换照常生效，不打扰用户
    }
  }

  @override
  Widget build(BuildContext context) {
    final PopTheme pt = _themeId == 'pop30' ? PopTheme.pop30 : PopTheme.pop70;
    // 🔴 PopThemeScope **必须罩在 MaterialApp 外面**，不能塞进 home:。
    //    home 只是根路由；Navigator 推出来的二级页（播放页）和
    //    showModalBottomSheet 的弹层都活在 MaterialApp 的 Overlay 里 ——
    //    它们在 MaterialApp **之下**、却不在 home 之下。
    //    放在 home 里 ⇒ 二级页取不到皮肤 ⇒ 曾经的「播放页白画面」事故。
    return PopThemeScope(
      theme: pt,
      child: MaterialApp(
        title: '接着奏乐',
        debugShowCheckedModeBanner: false,
        // 两套皮肤都是深色 —— 显式锁死 theme 通道，防止系统深浅色模式抢权
        themeMode: ThemeMode.light,
        theme: buildAppTheme(pt),
        // ThemeData 已带 scaffoldBackgroundColor，二级页的 Scaffold 一样是深色底
        home: LibraryPage(
          onToggleTheme: _toggleTheme,
          themeName: pt.label,
        ),
      ),
    );
  }
}

class LibraryPage extends StatefulWidget {
  const LibraryPage({
    super.key,
    required this.onToggleTheme,
    required this.themeName,
  });

  final VoidCallback onToggleTheme;
  final String themeName;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final OnAudioQuery _query = OnAudioQuery();

  // 播放器：一个实例够用（just_audio_background 也只支持单实例）。
  // N5：maxSkipsOnError 的默认值是 0 —— 队列里只要有一个坏文件就会卡在那儿。
  //     显式给个上限，坏文件自动跳过，不拖垮整条队列。
  final AudioPlayer _player = AudioPlayer(maxSkipsOnError: 5);
  // N5：界面下标跟着播放器的 currentIndex 走，自动切歌时界面才跟得上
  StreamSubscription<int?>? _ciSub;

  // N5：整库队列。装成功后缓存下来，之后切歌只 seek 不重建
  //（115 首要是一首歌就重建一次队列，纯属浪费）。
  List<AudioSource>? _sources;

  // ===== N6：评分 =====
  // 键 = 文件名（含扩展名）。选它的三个理由：① 不受「取不到标签」的兜底值影响
  // ② 不随排序变化而漂移 ③ 字段全同的两首歌也能靠 uri 区分（见 _isPlaying）
  //（N7 起不再「与电脑版 ratings.json 同构」—— 那条种子导入通道已删除）
  Map<String, int> _stars = <String, int>{};
  static const String _kStarsKey = 'shiyi_mobile_ratings_v1';
  int _ratedCount = 0; // 曲库里已评分的首数（副标题显示用）

  // ===== N10：移除 = App 内标记隐藏 =====
  // 🔴 只记一个文件名黑名单，**一个字节的文件都不动**。
  //    手机扫描的是全盘媒体库，不是 App 自己的文件夹 —— 移动系统媒体文件既可能
  //    被 Android 分区存储拒绝，语义也怪（用户只是不想在列表里看到它，不是要删歌）。
  //    键同样用文件名（与评分同一套理由），随时可恢复。
  Set<String> _hidden = <String>{};
  static const String _kHiddenKey = 'shiyi_player_hidden_v1';
  int _sameNameGroups = 0; // 诊断：曲库里有几组同名文件（同名会共享同一份评分）

  // 排序模式：'title' 按标题升序（默认） | 'stars' 按星级降序
  String _sortMode = 'title';

  // ===== N7：搜索 =====
  // 只作为「视图过滤条件」存在 —— 绝不改写 _songs，绝不重建播放队列。
  // 🔴 现有列表代码全程按下标工作，过滤后必须做下标映射（见 _realIndex / _isPlaying）。
  String _searchText = '';
  final TextEditingController _searchCtl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  // checking | denied | loading | ready | empty | failed
  String _stage = 'checking';
  List<_Song> _songs = <_Song>[];
  int _filteredOut = 0;
  String _err = '';

  int _index = -1; // 正在播第几首，-1 = 没在播
  double? _dragMs; // 拖动进度条时的临时值（避免被 positionStream 拉回）

  /// 当前皮肤。State 级 getter —— 本类所有方法直接 `pt.xxx` 取用。
  PopTheme get pt => PopThemeScope.of(context);

  /// N11.4：取盘闸门。
  ///
  /// 🔴 为什么需要：`_player.stop()` 之后 `currentIndexStream` 仍可能吐出旧下标，
  ///    而 `_index` 已被置 -1（空转盘态）—— 监听里 `idx == _index` 不成立，
  ///    旧下标会把「已取出的唱片」又写回底栏（用户看到盘自己跳回来）。
  ///    取盘/定时停止时置 true，任何一次新点歌（_play）复位。
  bool _ejected = false;

  /// N11 追加：当前播放模式（顺序 / 随机 / 单曲循环），持久化在本地。
  ///
  /// 🔴 为什么是 `ValueNotifier` 而不是普通字段 + setState：
  ///    播放页是 `Navigator.push` 出去的**另一个路由**，活在 Overlay 里 ——
  ///    曲库页 setState 不会重建它（N10.1 白画面就是栽在同一个作用域认知上）。
  ///    用 Notifier 让播放页自己订阅，模式一变按钮立刻跟着变。
  /// 为什么不去订阅 player 的 shuffle/loop 两个流：这两个开关只有本 App 会改
  ///    （通知栏没有这组控件），订阅它们换不来任何正确性，只会多两层嵌套。
  final ValueNotifier<_PlayMode> _mode =
      ValueNotifier<_PlayMode>(_PlayMode.sequence);

  /// N11.4：评分的「脏标记」。
  ///
  /// 🔴 为什么需要：播放页是 `Navigator.push` 出去的**另一个路由**，
  ///    曲库页 setState 不会重建它。`_stars` 虽然是同一个 Map 对象（改了就变），
  ///    但**没人通知播放页重绘** —— 所以点了星，数据存进去了，画面不动，
  ///    退到列表才看见。（与 N11.1 模式按钮、N10.1 白画面同一个作用域认知。）
  final ValueNotifier<int> _starsRev = ValueNotifier<int>(0);

  /// N11.2：随包封面索引（key -> 原始文件名），读 assets/covers/index.json。
  /// 空 = 一张都没有，全部走原来的「内嵌封面 → 生成色块」链路。
  Map<String, String> _coverIndex = <String, String>{};
  static const String _kPlayModeKey = 'shiyi_player_playmode_v1';

  @override
  void initState() {
    super.initState();
    // N5：自动切歌交给播放器自己（队列 + LoopMode.all），这里只负责让界面跟上。
    // ⚠️ 千万别在这里再监听 processingState==completed 去手动切下一首 ——
    //    会和播放器自己的切歌叠加，表现成「一首歌没放完就跳两首」。
    _ciSub = _player.currentIndexStream.listen((int? idx) {
      // _ejected：取盘后播放器再吐旧下标也不许写回（见字段注释）
      if (!mounted || idx == null || idx == _index || _ejected) return;
      setState(() {
        _index = idx;
        _dragMs = null;
      });
    });
    // N8：搜索框聚焦态要重绘（描边变色）—— FocusNode 变化不会自己触发 setState
    _searchFocus.addListener(() {
      if (mounted) setState(() {});
    });
    _boot();
  }

  @override
  void dispose() {
    _ciSub?.cancel();
    _searchCtl.dispose(); // N7
    _searchFocus.dispose(); // N7
    _sleepTimer?.cancel(); // N10：睡眠定时
    _mode.dispose(); // N11：播放模式通知器
    _starsRev.dispose(); // N11.4：评分脏标记
    _player.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    if (!mounted) return;
    setState(() {
      _stage = 'checking';
    });
    bool granted = false;
    try {
      granted = await _query.permissionsStatus();
    } catch (e) {
      granted = false;
    }
    if (!mounted) return;
    if (!granted) {
      setState(() {
        _stage = 'denied';
      });
      return;
    }
    // N6：先把评分读出来，_load() 里统计「已评 N 首」才是准的
    await _loadStars();
    // N10：隐藏名单也要**先于** _load() 读出来，否则扫描时过滤不到
    await _loadHidden();
    // N11 追加：播放模式也要在第一次点歌之前读出来，否则第一首会按顺序播
    await _loadPlayMode();
    // N11.2：随包封面索引（读不到就空集，不阻塞启动）
    await _loadCoverIndex();
    await _load();
  }

  /// N11.2：读随包封面索引。失败一律当「没有」，绝不让它拖住启动。
  Future<void> _loadCoverIndex() async {
    try {
      final String raw = await rootBundle.loadString('assets/covers/index.json');
      final Map<String, dynamic> map = jsonDecode(raw) as Map<String, dynamic>;
      final Map<String, String> out = <String, String>{};
      map.forEach((String k, dynamic v) => out[k] = v.toString());
      _coverIndex = out;
    } catch (e) {
      _coverIndex = <String, String>{};
    }
  }

  /// N11 追加：读上次的播放模式（读不到就用「顺序」）。
  Future<void> _loadPlayMode() async {
    try {
      final String? v =
          await SharedPreferencesAsync().getString(_kPlayModeKey);
      if (v == null) return;
      for (final _PlayMode m in _PlayMode.values) {
        if (m.name == v) {
          _mode.value = m;
          break;
        }
      }
    } catch (e) {
      // 读不到不致命：默认顺序播放
    }
  }

  /// N11 追加：把当前模式落到播放器上。
  ///
  /// 🔴 **每次重建队列之后都必须再调一次** —— `setAudioSources` 会把
  /// shuffle/loop 状态重置回默认（顺序），不重设的话「单曲循环」会在
  /// 排序/隐藏/重新扫描之后悄悄失效，且界面上还显示「单曲循环」。
  Future<void> _applyPlayMode() async {
    try {
      await _player.setShuffleModeEnabled(_mode.value.shuffleOn);
      await _player.setLoopMode(_mode.value.loop);
    } catch (e) {
      // 切换失败不致命：最坏是按顺序播
    }
  }

  /// N11 追加：点一下换下一档（顺序 → 随机 → 单曲 → 顺序）。
  Future<void> _cyclePlayMode() async {
    _mode.value = _mode.value.next;
    await _applyPlayMode();
    try {
      await SharedPreferencesAsync().setString(_kPlayModeKey, _mode.value.name);
    } catch (e) {
      // 存不下不致命：下次打开回到顺序
    }
  }

  Future<void> _ask() async {
    bool granted = false;
    try {
      granted = await _query.permissionsRequest();
    } catch (e) {
      granted = false;
    }
    if (!mounted) return;
    if (granted) {
      await _load();
    } else {
      setState(() {
        _stage = 'denied';
      });
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _stage = 'loading';
    });
    // 重新扫描后曲目可能变了，停掉当前播放并把状态清干净，避免"声音还在响但界面找不到它"
    try {
      await _player.stop();
    } catch (e) {
      // 播放器还没初始化过，忽略
    }
    _index = -1;
    _dragMs = null;
    // N5：曲库要重扫了，队列必须作废重建 ——
    // 否则「界面上的第 3 首」和「队列里的第 3 首」会错位（还播着旧列表里的歌）。
    _sources = null;

    try {
      // 不传查询参数，用插件默认行为（外部存储 / 按标题升序），减少 API 签名差异风险。
      final List<SongModel> raw = await _query.querySongs();
      final List<_Song> all = raw.map(_toSong).toList();

      // 只留媒体库标记为「音乐」的，甩掉铃声 / 提示音 / 录音。
      // 兜底：万一全被滤掉（个别机型 is_music 全为 0），就退回全量，绝不显示空白。
      final List<_Song> music = all.where((_Song s) => s.isMusic).toList();
      final List<_Song> music2 = music.isEmpty ? all : music;
      // N5：队列要求「列表下标 == 队列下标」严格一一对应，
      // 所以拿不到任何可播地址的僵尸条目必须先剔掉（否则整库下标后移、全错位）。
      final List<_Song> kept = music2
          .where((_Song s) => s.uri.isNotEmpty || s.data.isNotEmpty)
          .toList();

      // N10：剔除被「移除」的歌（App 内标记隐藏）。只是不纳入列表，文件没动。
      final List<_Song> shown =
          kept.where((_Song s) => !_hidden.contains(s.fileName)).toList();

      if (!mounted) return;
      setState(() {
        _songs = shown;
        _sortSongs(); // N6：按当前排序模式排列（默认按标题）
        _filteredOut = all.length - kept.length;
        _stage = kept.isEmpty ? 'empty' : 'ready';

        // N6：统计「曲库里已评了几首」
        _ratedCount = 0;
        for (final _Song s in _songs) {
          if ((_stars[s.fileName] ?? 0) > 0) _ratedCount++;
        }

        // N6 诊断：同名文件会**共享同一份评分**（键是文件名）。
        // 这里不预先假设「手机上没有重名」—— 把它显示出来，让事实自己说话。
        final Map<String, int> cnt = <String, int>{};
        for (final _Song s in _songs) {
          if (s.fileName.isNotEmpty) {
            cnt[s.fileName] = (cnt[s.fileName] ?? 0) + 1;
          }
        }
        int dup = 0;
        cnt.forEach((String k, int v) {
          if (v > 1) dup++;
        });
        _sameNameGroups = dup;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _err = '$e';
        _stage = 'failed';
      });
    }
  }

  /// 插件对象 -> 纯字符串。所有字段访问都包 try，任何意外都退化成兜底值。
  _Song _toSong(SongModel m) {
    String title = '';
    try {
      title = _txt(m.title).trim();
    } catch (e) {
      title = '';
    }
    if (title.isEmpty) {
      try {
        title = _txt(m.displayNameWOExt).trim();
      } catch (e) {
        title = '';
      }
    }

    String artist = '';
    try {
      artist = _txt(m.artist).trim();
    } catch (e) {
      artist = '';
    }

    int durMs = 0;
    try {
      durMs = _intOf(m.duration);
    } catch (e) {
      durMs = 0;
    }

    bool isMusic = true; // 取不到就当它是音乐，宁可多显示也不漏
    try {
      isMusic = m.isMusic == true;
    } catch (e) {
      isMusic = true;
    }

    String uri = '';
    try {
      uri = _txt(m.uri).trim();
    } catch (e) {
      uri = '';
    }

    String data = '';
    try {
      data = _txt(m.data).trim();
    } catch (e) {
      data = '';
    }

    // N6：评分键。`displayName` 就是「文件名含扩展名」。
    // 别拿 `displayNameWOExt`（去掉扩展名的版本）当键 ——
    // 它与用于**显示**的 title 是两回事，混用会让键不稳定。
    String fileName = '';
    try {
      fileName = _txt(m.displayName).trim();
    } catch (e) {
      fileName = '';
    }
    if (fileName.isEmpty && data.isNotEmpty) {
      fileName = data.split('/').last; // 兜底：从真实路径取末段
    }

    // N10：封面钥匙（QueryArtworkWidget 的必填参数）。
    // 取不到给 0 —— 0 不是合法的音乐 id，组件会走 nullArtworkWidget 兜底，
    // 既不会崩，也不会错显示成别的歌的封面。
    int id = 0;
    try {
      id = m.id;
    } catch (e) {
      id = 0;
    }

    return _Song(title.isEmpty ? '未知曲目' : title, artist, _mmss(durMs), durMs,
        isMusic, uri, data, fileName, id);
  }

  // ===== N6：评分 =====

  /// 载入评分（只读手机本地）。
  ///
  /// N7：**删掉了「导入电脑版星星」的种子逻辑** —— 那**不是产品功能，是开发者便利**。
  /// 目标用户电脑上没有数据；预置开发者的私人数据方向也是错的
  /// （低概率会给「文件名恰好相同」的他人歌曲空降星级）。见 节点进度.md §二十二。
  Future<void> _loadStars() async {
    String? raw;
    try {
      final SharedPreferencesAsync prefs = SharedPreferencesAsync();
      raw = await prefs.getString(_kStarsKey);
    } catch (e) {
      raw = null; // 读不出来就当「还没评分」，绝不因此让 App 起不来
    }

    final Map<String, int> m = <String, int>{};
    if (raw != null && raw.isNotEmpty) {
      try {
        final Object? j = jsonDecode(raw);
        if (j is Map) {
          j.forEach((Object? k, Object? v) {
            final int n = _intOf(v);
            if (k != null && n >= 1 && n <= 5) {
              m['$k'] = n;
            }
          });
        }
      } catch (e) {
        // 数据坏了就当作空，不崩
      }
    }
    if (!mounted) return;
    setState(() {
      _stars = m;
    });
  }

  /// 落盘。写失败不致命（内存里的评分照常生效），所以静默处理。
  Future<void> _saveStars() async {
    try {
      await SharedPreferencesAsync().setString(_kStarsKey, jsonEncode(_stars));
    } catch (e) {
      // 忽略：这次没存住而已
    }
  }

  // ===== N10：移除（App 内隐藏，不动文件）=====

  Future<void> _loadHidden() async {
    String? raw;
    try {
      raw = await SharedPreferencesAsync().getString(_kHiddenKey);
    } catch (e) {
      raw = null; // 读不出来就当「没隐藏任何歌」，绝不因此让 App 起不来
    }
    final Set<String> m = <String>{};
    if (raw != null && raw.isNotEmpty) {
      try {
        final Object? j = jsonDecode(raw);
        if (j is List) {
          for (final Object? v in j) {
            if (v != null) m.add('$v');
          }
        }
      } catch (e) {
        // 数据坏了就当空，不崩
      }
    }
    if (!mounted) return;
    setState(() {
      _hidden = m;
    });
  }

  Future<void> _saveHidden() async {
    try {
      await SharedPreferencesAsync()
          .setString(_kHiddenKey, jsonEncode(_hidden.toList()));
    } catch (e) {
      // 忽略：这次没存住而已
    }
  }

  void _toast(String s) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s), duration: const Duration(seconds: 2)),
    );
  }

  /// 长按一首歌 → 底部菜单。
  void _showSongMenu(_Song s) {
    showModalBottomSheet(
      context: context,
      backgroundColor: pt.panel,
      builder: (BuildContext c) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                leading: Icon(Icons.visibility_off_outlined, color: pt.muted),
                title: Text('不再显示这首歌',
                    style: TextStyle(fontSize: TS.base, color: pt.text)),
                subtitle: Text(
                  s.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: TS.xs, color: pt.textLow),
                ),
                onTap: () {
                  Navigator.pop(c);
                  _hide(s);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  /// 隐藏一首歌（只记黑名单，文件一个字节都不动）。
  ///
  /// 🔴 列表一变，N5 那条「队列顺序 = 列表顺序」的对应关系就断了 ——
  ///    所以必须照 _setSort 的套路来：**作废并重建队列**。
  ///    不这么做的话界面高亮会指到别的歌，甚至播的还是旧列表里那一首。
  Future<void> _hide(_Song s) async {
    if (s.fileName.isEmpty) return; // 拿不到文件名就没法存

    final bool hidingPlaying =
        _index >= 0 && _index < _songs.length && _isPlaying(s);
    final _Song? playing =
        (_index >= 0 && _index < _songs.length) ? _songs[_index] : null;
    final Duration pos = _player.position;

    setState(() {
      _hidden.add(s.fileName);
      _songs.removeWhere((_Song x) => x.fileName == s.fileName);
    });
    await _saveHidden();
    _toast('已隐藏「${s.title}」· 可在「已隐藏」里恢复');

    // 正在播的就是这首 ⇒ 它已经不在列表里了，直接停掉最干净，
    // 不留「播着一首列表里没有的歌」这种状态不一致。
    if (hidingPlaying) {
      try {
        await _player.stop();
      } catch (e) {
        // 忽略
      }
      if (!mounted) return;
      setState(() {
        _index = -1;
        _sources = null;
      });
      return;
    }

    if (playing == null) {
      _sources = null; // 没在播：只作废队列，下次点歌自然会重建
      return;
    }

    final int ni = _songs.indexWhere(
        (_Song x) => x.fileName == playing.fileName && x.uri == playing.uri);
    if (ni < 0) {
      _sources = null;
      return;
    }
    if (mounted) {
      setState(() {
        _index = ni;
      });
    }
    try {
      final List<AudioSource> built = _buildSources();
      await _player.setAudioSources(built,
          initialIndex: ni, initialPosition: pos);
      // N11：重建队列后必须重设模式 —— setAudioSources 会把 shuffle/loop 打回默认
      await _applyPlayMode();
    } catch (e) {
      _sources = null;
    }
  }

  /// 恢复：重新扫描把歌加回列表（增量插入容易写错下标，重扫最稳）。
  Future<void> _unhide(String fileName) async {
    setState(() {
      _hidden.remove(fileName);
    });
    await _saveHidden();
    await _load();
  }

  /// 已隐藏清单，点某首即恢复。
  void _showHiddenSheet() {
    final List<String> names = _hidden.toList()..sort();
    showModalBottomSheet(
      context: context,
      backgroundColor: pt.panel,
      builder: (BuildContext c) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Text(
                  '已隐藏 ${names.length} 首 · 点一下恢复',
                  style: TextStyle(fontSize: TS.xs, color: pt.muted),
                ),
              ),
              ListView.builder(
                shrinkWrap: true,
                itemCount: names.length,
                itemBuilder: (BuildContext c2, int i) {
                  return ListTile(
                    title: Text(names[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: TS.base, color: pt.text)),
                    trailing: Icon(Icons.undo, size: 18, color: pt.accent),
                    onTap: () {
                      Navigator.pop(c);
                      _unhide(names[i]);
                    },
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  /// 点第 n 颗星。**再点同一颗 = 取消评分**（给错了得能退）。
  void _rate(_Song s, int n) {
    if (s.fileName.isEmpty) return; // 拿不到文件名就没法存，直接忽略
    setState(() {
      if ((_stars[s.fileName] ?? 0) == n) {
        _stars.remove(s.fileName);
      } else {
        _stars[s.fileName] = n;
      }
      _ratedCount = 0;
      for (final _Song x in _songs) {
        if ((_stars[x.fileName] ?? 0) > 0) _ratedCount++;
      }
    });
    _starsRev.value++; // N11.4：通知播放页重绘（它不在本页的子树里）
    _saveStars();
  }

  /// 按当前模式**原地**重排 _songs。
  /// 星级排序的**次级键是标题** —— 同星级内部顺序稳定，不会每次刷新都乱跳。
  // ===== N7：搜索 =====

  /// 可见列表 = 在「**已排序**的 `_songs`」之上做关键词过滤。
  ///
  /// 🔴 刻意**不缓存为 state** —— 每次从 (`_songs` 当前顺序 + `_searchText`) 纯函数算出。
  ///    这样「切排序后搜索结果自动跟着变」，永远不会出现「列表变了但缓存没更新」的
  ///    失同步。110 首的过滤是 O(n)，每帧算一次也远小于一帧预算。
  List<_Song> _visList() {
    final String q = _searchText.trim().toLowerCase();
    if (q.isEmpty) return _songs;
    // 空格分隔 = 多个关键词，**全部命中**才算（例如「花 鸦」也能搜到「花鸦 - 雾屿霓虹」）
    final List<String> keys = q
        .split(RegExp(r'\s+'))
        .where((String k) => k.isNotEmpty)
        .toList();
    if (keys.isEmpty) return _songs;
    return _songs.where((_Song s) {
      // 搜「曲名 + 歌手 + 文件名」。
      // 文件名**必须在**：少数歌的 ID3 标签损坏、曲名显示成 `??`，
      // 只有靠文件名才搜得到它们。
      final String hay = '${s.title} ${s.artist} ${s.fileName}'.toLowerCase();
      for (final String k in keys) {
        if (!hay.contains(k)) return false;
      }
      return true;
    }).toList();
  }

  /// 这一首是不是「正在播的那首」。
  ///
  /// 🔴 **不能比下标** —— 过滤之后「显示下标」和 `_songs` 下标已经对不上，
  ///    比下标会把黄铜高亮打在一首根本没在放的歌上。
  ///    改比「文件名 + uri」：uri 对应唯一一条 MediaStore 记录，
  ///    与「当前是第几首」无关，因此过滤前后都成立。
  bool _isPlaying(_Song s) {
    if (_index < 0 || _index >= _songs.length) return false;
    final _Song p = _songs[_index];
    return s.fileName == p.fileName && s.uri == p.uri;
  }

  /// 过滤视图里的对象 → `_songs` 里的**真实下标**（找不到返回 -1）。
  ///
  /// `_Song` 没有重写 `operator ==`（已读码确认）⇒ `indexOf` 走**引用相等**；
  /// 而 `_visList()` 返回的是同一批对象引用，故定位可靠、不会被「字段全同的两首歌」骗。
  int _realIndex(_Song s) => _songs.indexOf(s);

  void _sortSongs() {
    _songs.sort((_Song a, _Song b) {
      if (_sortMode == 'stars') {
        final int sa = _stars[a.fileName] ?? 0;
        final int sb = _stars[b.fileName] ?? 0;
        if (sa != sb) return sb.compareTo(sa); // 星级降序
      }
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
  }

  /// 切换排序。
  /// 🔴 关键：列表顺序一变，N5 那条「**队列顺序 = 列表顺序**」的对应关系就断了，
  /// 所以必须**作废并重建队列**；正在播放时还得把「同一首歌的同一秒」接回去 ——
  /// 否则界面高亮会指到别的歌，甚至播的还是旧顺序里的那一首。
  Future<void> _setSort(String mode) async {
    if (_sortMode == mode) return;

    final _Song? playing =
        (_index >= 0 && _index < _songs.length) ? _songs[_index] : null;
    final Duration pos = _player.position;
    final bool wasPlaying = _player.playing;

    setState(() {
      _sortMode = mode;
      _sortSongs();
      _dragMs = null;
    });

    if (playing == null) {
      _sources = null; // 没在播：只作废队列，下次点歌自然会重建
      return;
    }

    // 按「文件名 + uri」认人找新下标 —— 不能按下标找，下标已经变了
    final int ni = _songs.indexWhere((_Song s) =>
        s.fileName == playing.fileName && s.uri == playing.uri);
    if (ni < 0) {
      _sources = null;
      return;
    }
    setState(() {
      _index = ni;
    });

    try {
      final List<AudioSource> built = _buildSources();
      await _player.setAudioSources(built,
          initialIndex: ni, initialPosition: pos);
      // N11：重建队列后必须重设模式 —— setAudioSources 会把 shuffle/loop 打回默认
      await _applyPlayMode();
      _sources = built;
      if (wasPlaying) {
        try {
          await _player.play();
        } catch (e) {
          // 续播失败不致命
        }
      }
    } catch (e) {
      _sources = null; // 重建失败：作废掉，下次点歌重建，不打扰用户
    }
  }

  // ===== 播放 =====

  /// 一首歌 -> 通知栏用的 MediaItem。
  /// 同一首歌必须稳定得到同一个 id，否则系统会把它当成两首，
  /// 表现为重复通知 / 封面缓存错乱。
  MediaItem _tagOf(_Song s, int i) {
    final String mediaId = s.uri.isNotEmpty ? s.uri : s.data;
    return MediaItem(
      id: mediaId.isEmpty ? 'idx-$i' : mediaId,
      title: s.title,
      artist: s.artist.isEmpty ? '未知歌手' : s.artist,
      duration: s.durMs > 0 ? Duration(milliseconds: s.durMs) : null,
    );
  }

  /// N5：把整个曲库建成一条播放队列。
  /// 顺序必须和 _songs 完全一致 —— 界面下标要直接当队列下标用。
  /// 逐首选源：content:// URI 优先（分区存储下最稳），拿不到才退文件路径。
  List<AudioSource> _buildSources() {
    final List<AudioSource> out = <AudioSource>[];
    for (int i = 0; i < _songs.length; i++) {
      final _Song s = _songs[i];
      final MediaItem tag = _tagOf(s, i);
      out.add(s.uri.isNotEmpty
          ? AudioSource.uri(Uri.parse(s.uri), tag: tag)
          : AudioSource.file(s.data, tag: tag));
    }
    return out;
  }

  Future<void> _play(int i) async {
    if (i < 0 || i >= _songs.length) return;
    final _Song s = _songs[i];
    if (!mounted) return;
    _ejected = false; // 新点歌 ⇒ 解除取盘闸门，currentIndexStream 恢复工作
    setState(() {
      _index = i;
      _dragMs = null;
    });

    try {
      final List<AudioSource>? q = _sources;
      if (q == null) {
        // 首次播放 / 重新扫描后：装整库队列，从点的这首开始
        final List<AudioSource> built = _buildSources();
        await _player.setAudioSources(built, initialIndex: i);
        // 循环整库：最后一首放完自动回第一首，不断播
        // N11：这里原本硬写 LoopMode.all，会让「单曲循环」在首次点歌后失效
        await _applyPlayMode();
        _sources = built;
      } else {
        // 队列已在，直接切轨道 —— 不重建队列（115 首重建一次太浪费）
        await _player.seek(Duration.zero, index: i);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('这首播不了：${s.title}')),
      );
      return;
    }

    try {
      await _player.play();
    } catch (e) {
      // play() 失败不致命（例如被音频焦点打断），静默即可
    }
  }

  void _next() {
    if (_songs.isEmpty) return;
    // 🔴 N11.1 修（2026-12-03 真机反馈：「随机实际是下一首，没有随机」）：
    //
    // 原来这里是 `(_index + 1) % _songs.length` 然后 _play(n) ——
    // **纯按下标算，完全绕过播放器的 shuffle 顺序**。
    // 后果：自动播完切歌（播放器管，会随机）与手动点 ⏭（按列表顺序）
    // 是两套逻辑，于是「随机」在手动切歌时表现得跟顺序一模一样。
    //
    // 正确做法：问播放器「下一首是谁」，让它按自己的 shuffle 顺序走。
    // 队列还没建（极少数情况）才退回按下标。
    if (_sources == null) {
      _play(_index < 0 ? 0 : (_index + 1) % _songs.length);
      return;
    }
    _player.seekToNext();
  }

  void _prev() {
    if (_songs.isEmpty) return;
    // 同 _next：上一首也要问播放器 —— 随机模式下「上一首」是 shuffle 顺序里的前一首，
    // 不是列表里的前一首。按下标算会让随机模式彻底失效。
    if (_sources == null) {
      _play(_index < 0
          ? 0
          : (_index - 1 + _songs.length) % _songs.length);
      return;
    }
    _player.seekToPrevious();
  }

  /// N11.4：播放 ↔ 暂停。底栏唱针点击/拨动、（播放页主键）共用这一份开关。
  void _togglePlay() {
    if (_player.playing) {
      _player.pause();
    } else {
      _player.play();
    }
  }

  /// N11.4：取盘（§12.1 条 4）——长按松手即丢弃：停播、清空当前曲，
  /// 底栏进「空转盘」态；再点列表任意一首即恢复（点歌走的就是 _play）。
  /// 动画（唱片飞出 260ms）在 _DockBar 里播完才调到这里，所以这里是「已飞走」之后的落点。
  Future<void> _ejectDisc() async {
    _ejected = true; // 先落闸，再 stop —— 顺序反了闸门就晚了
    try {
      await _player.stop();
    } catch (e) {
      // 停不掉不致命（例如播放器还没初始化）
    }
    if (!mounted) return;
    setState(() {
      _index = -1;
      _dragMs = null;
    });
  }

  // ===== 界面 =====

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        // bottom: false —— 转盘通栏必须贴到**真屏幕底**（§12.2 定稿是 731..851 整块），
        // 留 SafeArea 底距会把黑胶托起一条缝，B 方案效果图里没有这条缝。
        // 底栏内部文字的 bottom:12 已经是给手势区留的量（规范原值，不再叠加）。
        top: true,
        bottom: false,
        // N11：左右内边距从「整体 Padding」下放到各子元素 ——
        // 这样底部播放条可以**通栏**（贴到屏幕两边），像唱片封套的一条腰封。
        // 通栏是这一版的关键：留 20px 边距的圆角卡是 N8/N9 的玩具语言。
        child: Padding(
          padding: const EdgeInsets.only(top: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // 标题：30px / 字距 1.2 —— 中文大标题松开字距才有「唱片内页」的排版味
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '接着奏乐',
                        style: TextStyle(
                          fontSize: TS.lg,
                          fontFamily: FT.serif, // N11.4：宋体标题
                          fontWeight: FontWeight.w700,
                          color: pt.text,
                          letterSpacing: 1.6,
                          height: 1.1,
                        ),
                      ),
                    ),
                    // N11：重新扫描从「文字按钮」降为「图标」——
                    // 它重要但不常用（N10 拍板必须留在列表页），占一个 40px 触控方块，
                    // 省下的横向空间全给计数与排序。文字按钮三个并列会互相抢注意力。
                    IconButton(
                      onPressed: _load,
                      icon: Icon(Icons.refresh, size: 18, color: pt.textLow),
                      tooltip: '重新扫描',
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints.tightFor(width: 40, height: 40),
                    ),
                  ],
                ),
              ),
              // 计数行：按**使用频率**分级 —— 排序（常用）→ muted；已隐藏（少用）→ low。
              // 走查修正②：三个文字按钮原本一样重，每次做选择它们互相竞争。
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        _subtitle(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: TS.xs,
                          color: pt.muted,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    // N6：排序切换。直接写当前模式，不用图标让人猜
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 30),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        foregroundColor: pt.muted,
                      ),
                      onPressed: _stage == 'ready'
                          ? () {
                              _setSort(_sortMode == 'stars' ? 'title' : 'stars');
                            }
                          : null,
                      child: Text(
                        _sortMode == 'stars' ? '排序：按星级' : '排序：按标题',
                        style: const TextStyle(
                            fontSize: TS.xs, letterSpacing: 0.3),
                      ),
                    ),
                    // N10：恢复入口**必须放在标题栏**，不能放列表底部 ——
                    // 万一所有歌都被隐藏，列表空了、底部入口跟着消失 ⇒ 用户再也恢复不回来。
                    if (_hidden.isNotEmpty)
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 30),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: pt.textLow,
                        ),
                        onPressed: _showHiddenSheet,
                        child: Text(
                          '已隐藏 ${_hidden.length}',
                          style: const TextStyle(
                              fontSize: TS.xs, letterSpacing: 0.3),
                        ),
                      ),
                  ],
                ),
              ),
              // N7：搜索框。**常驻单行**（比「点图标再展开」少一次点击）。
              // 只在曲库就绪后出现 —— 没歌可搜时摆个搜索框是噪音。
              if (_stage == 'ready')
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: _searchField(),
                ),
              const SizedBox(height: 14),
              Expanded(
                // N11.4：**去掉整块横向内边距**，下放到每一行 ——
                //      否则「正在播放」的底色只能在 20 内边距里缩着，拉不通栏。
                //      现在行内 padding 20、底色出血到屏幕两边（唱片封套的腰封逻辑）。
                //
                // N11.5：**底栏改成这里的浮层**（原来它是 Column 的最后一个孩子，
                //      占掉 120 高，把列表硬截在它上方 = 一条黑带）。
                //      现在列表铺满到真屏幕底、行从唱片底下穿过去；
                //      腰封 y≥60 那段仍然盖住行（那是「腰封」的本意），
                //      y<60 的透明带能看到行 —— 十一 12-10 第 4 条要的就是这个。
                child: Stack(
                  children: <Widget>[
                    Positioned.fill(child: _body()),
                    if (_stage == 'ready')
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: _dockBar(),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _subtitle() {
    if (_stage == 'ready') {
      // N7：搜索命中数。延续「关键计数恒常显示」纪律 ——
      //     搜索时必须能看到命中几首，否则「列表怎么空了」和「搜不到」
      //     在界面上长得一模一样，用户无法区分。
      final String hit =
          _searchText.trim().isEmpty ? '' : ' · 找到 ${_visList().length} 首';
      // N11：已评数从底部诊断串**升到门面行** —— 它是使用者自己积累的东西，
      //      不是开发者信息；诊断串只留异常项。
      return '共 ${_songs.length} 首　已评 $_ratedCount$hit';
    }
    return '手机版 · 曲库 $kBuild';
  }

  /// N10：诊断串 —— 从标题正下方**挪到列表底部**的小字。
  ///
  /// 🔴 这是「换位置」，不是「隐藏」：这几条计数在排查问题时是唯一线索，
  ///    恒常显示（零值也显示）的纪律一条不改，见下面对 N6 踩坑的引用。
  /// N11：已评数升到门面行（_subtitle），这里只留**异常项**，
  ///      但「已滤掉 N 首」零值也照常显示 —— 它是判断扫描是否正常的第一条线索。
  Widget _diagnosticsLine() {
    if (_stage != 'ready') return const SizedBox.shrink();
    // 🔴 N6 踩坑修正（详见 节点进度.md §二十二）：
    //   旧写法「零值时整段消失」，而「评分一条都没匹配上」恰恰就是零值，
    //   结果失败在界面上看起来像「功能没做出来」，用户无法提供任何线索。
    final int orphan = _stars.length - _ratedCount;
    final String star =
        orphan > 0 ? ' · ⚠️ 另有 $orphan 条评分找不到对应文件' : '';
    final String dup = _sameNameGroups > 0 ? ' · ⚠️ $_sameNameGroups 组同名' : '';
    // N11.2 诊断：随包封面命中几个。一个都没命中时，把第一首的真实文件名打出来 ——
    // 手机端的 DISPLAY_NAME 与电脑上的文件名未必逐字一致，这条是唯一能取证的地方。
    final int cov =
        _songs.where((_Song s) => coverAssetOf(s, _coverIndex) != null).length;
    final String coverStr =
        ' · 封面 $cov/${_songs.length}（索引 ${_coverIndex.length}）';
    final String dbg = (cov == 0 && _songs.isNotEmpty)
        ? '\n诊断：${_songs.first.fileName} → '
            '${_hash(_songs.first.fileName).toRadixString(16)}'
        : '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Text(
        '已滤掉 $_filteredOut 首铃声/提示音$star$dup$coverStr$dbg',
        maxLines: 2,
        style: TextStyle(fontSize: TS.xs, color: pt.textLow, height: 1.5),
      ),
    );
  }

  // ===== N11 P1：没有列表可看时的状态页 =====
  //
  // 为什么必须做：空曲库 / 扫描中 / 无权限 是**首次打开必经的三个画面**，
  // N10 里它们只是几行单调文字 —— 用户第一次见到的就是最丑的那一屏。
  // 走查报告把它列为 P1（落码前必须处理）。
  //
  // 版式 = 唱片内页语言：**左对齐**（不是居中）、上方 48 大留白、
  // 23 级标题 + 13 级正文、零装饰（无插图、无卡片框、无投影）。
  // 三个状态共用同一套骨架，差别只在文案与动作按钮 —— 版式统一才像一本书，
  // 每个状态各设计一套只会变成三张不同的海报。
  Widget _stateView({
    required String title,
    String? body,
    Widget? action,
    bool skeleton = false,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 48, 20, 24),
      children: <Widget>[
        Text(
          title,
          style: TextStyle(
            fontSize: TS.md,
            fontWeight: FontWeight.w700,
            color: pt.text,
            height: 1.3,
            letterSpacing: 0.4,
          ),
        ),
        if (body != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            body,
            style: TextStyle(
              fontSize: TS.xs,
              color: pt.muted,
              height: 1.75,
              letterSpacing: 0.2,
            ),
          ),
        ],
        if (action != null) ...<Widget>[
          const SizedBox(height: 24),
          Align(alignment: Alignment.centerLeft, child: action),
        ],
        if (skeleton) ...<Widget>[
          const SizedBox(height: 36),
          for (int i = 0; i < 3; i++) _skeletonRow(i),
        ],
      ],
    );
  }

  /// 扫描中的「列表即将出现」骨架：三条 40px 色块 + 两条横条。
  /// **刻意不闪动** —— 动效在这里纯属炫技，且省电是战略层目标。
  Widget _skeletonRow(int i) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: pt.raised,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 120.0 + (i % 3) * 34,
                  height: 12,
                  color: pt.raised,
                ),
                const SizedBox(height: 8),
                Container(
                  width: 72.0 + (i % 2) * 26,
                  height: 10,
                  // 用 raised 而不是 panel：panel(#1B1917) 压在 ink(#131110) 上几乎看不见，
                  // 骨架就只剩一条线。层级改由**高度**区分（12 对 10），不靠色差。
                  color: pt.raised,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 主动作按钮：赭石实底。**全 App 只有两处用赭石实底** ——
  /// 播放键和这里（「授予权限」是首次打开唯一必须做的事）。
  Widget _primaryAction(String label, VoidCallback onTap) {
    return TextButton(
      style: TextButton.styleFrom(
        backgroundColor: pt.accent,
        foregroundColor: pt.ink,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(
          fontSize: TS.xs,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
      onPressed: onTap,
      child: Text(label),
    );
  }

  /// 次动作按钮：1px 细线描边，无填充。描边宽度 1 —— N11 的线只有这一种粗细。
  Widget _outlineAction(String label, VoidCallback onTap) {
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: pt.text,
        side: BorderSide(color: pt.line, width: 1),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontSize: TS.xs, letterSpacing: 0.8),
      ),
      onPressed: onTap,
      child: Text(label),
    );
  }

  Widget _body() {
    if (_stage == 'checking' || _stage == 'loading') {
      return _stateView(
        title: '正在读取',
        body: '首次扫描约需几秒，之后每次打开都会快很多。',
        skeleton: true,
      );
    }
    if (_stage == 'denied') {
      return _stateView(
        title: '需要「音乐和音频」权限',
        body: '安卓 13 起，读取本地音乐要单独授权。\n'
            '点下面的按钮，在系统弹窗里选「允许」。\n\n'
            '没有它一首歌都读不到；但这个 App 不联网，'
            '你的音乐不会离开这台手机。',
        action: _primaryAction('授予权限', _ask),
      );
    }
    if (_stage == 'failed') {
      return _stateView(
        title: '读取失败',
        body: '$_err\n\n先点右上角 ↻ 重试一次；还是不行就把上面这行发给小U。',
        action: _outlineAction('重试', _load),
      );
    }
    if (_stage == 'empty') {
      return _stateView(
        title: '一首歌都没扫到',
        body: '最常见的两个原因：\n\n'
            '1. 音乐被放在了 Android/data/… 里面\n'
            '   （安卓 11 起系统不索引这个目录，任何播放器都扫不到）\n\n'
            '2. 刚拷进来，系统媒体库还没入库\n\n'
            '办法：把音乐挪到「内部存储 / Music /」或「Download /」，再点右上角 ↻。',
        action: _outlineAction('重新扫描', _load),
      );
    }
    // N10：歌全被隐藏了 —— 列表会是空的，必须说清楚为什么、怎么恢复，
    //      否则用户看到一片空白只能以为是 App 坏了。
    if (_songs.isEmpty && _hidden.isNotEmpty) {
      return _stateView(
        title: '列表里的歌都被隐藏了',
        body: '点标题栏的「已隐藏 ${_hidden.length}」可以逐首恢复。',
        action: _outlineAction('查看已隐藏', _showHiddenSheet),
      );
    }
    // N7：搜索无命中 → 明确说「没找到」，绝不给一片空白。
    //（空白会让用户分不清「搜不到」和「App 坏了」）
    if (_searchText.trim().isNotEmpty && _visList().isEmpty) {
      return _stateView(
        title: '没找到「${_searchText.trim()}」',
        body: '可以搜歌名、歌手或文件名。',
      );
    }
    // N10：列表 + 底部诊断串。诊断串原本挂在标题正下方（开发者信息占了门面），
    //      现在降到列表底部小字 —— 仍然可见，只是不再抢第一眼。
    return Column(
      children: <Widget>[
        Expanded(child: _songList()),
        // N11.5：诊断串默认不显示（`kShowDiag`）—— 它把列表截出一条黑带，
        // 十一 12-10 第 3 条点名删掉。统计数据仍照常算，只是不占版面。
        if (kShowDiag) _diagnosticsLine(),
      ],
    );
  }

  /// N7：搜索框。常驻单行 —— 放大镜 + 输入框 + 有输入才出现的 ✕。
  ///
  /// N11：改成 **s1 实底、零边框**。暗底上描边是无效装饰（看走查：描边+投影堆叠
  /// = 塑料玩具感），层次交给「比页底亮一档的面板色」就够了。
  /// 聚焦信号只保留一处：放大镜换成赭石 —— 不改变布局、不闪。
  Widget _searchField() {
    final bool focused = _searchFocus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOutCubic,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: pt.panel,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.search,
              size: 18, color: focused ? pt.accent : pt.textLow),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchCtl,
              focusNode: _searchFocus,
              style: TextStyle(fontSize: TS.base, color: pt.text),
              cursorColor: pt.accent,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: '搜索歌名 / 歌手 / 文件名',
                hintStyle: TextStyle(fontSize: TS.base, color: pt.textLow),
              ),
              onChanged: (String v) {
                setState(() {
                  _searchText = v;
                });
              },
            ),
          ),
          // ✕ 只在有输入时出现，平时不占视觉噪音
          if (_searchText.isNotEmpty)
            GestureDetector(
              behavior: HitTestBehavior.opaque, // 扩大点击区，别被父级抢走
              onTap: () {
                _searchCtl.clear();
                setState(() {
                  _searchText = '';
                });
              },
              child: Padding(
                padding: EdgeInsets.only(left: 8, top: 4, bottom: 4),
                child: Icon(Icons.close, size: 18, color: pt.muted),
              ),
            ),
        ],
      ),
    );
  }

  // N11：`_hint` / `_permissionCard` / `_emptyCard` 三个旧状态视图已删除，
  // 全部并入上面的 `_stateView` —— 同一套版式，只换文案与动作按钮。

  /// N11.4：统一图标入口。素材是 96×96 透明底纯白 PNG，靠 srcIn 染色。
  ///
  /// 为什么不用 `Icons.*`：Material 自带的是实心套系，做不出定稿要求的
  /// 「线性 + 圆润 + 粗细统一」；这套形状来自 iconfont，只能贴图。
  Widget _ic(String name, double size, Color color) {
    return Image.asset(
      'assets/icons/$name.png',
      width: size,
      height: size,
      color: color,
      colorBlendMode: BlendMode.srcIn,
      filterQuality: FilterQuality.high,
      gaplessPlayback: true,
    );
  }

  /// N6：5 颗可点的小星。
  /// ⚠️ 星星自己得**吃掉点击事件**（HitTestBehavior.opaque），否则会穿透到整行的
  ///    InkWell 上去，变成「想打星结果触发了播放」。嵌套手势里最内层优先，这是关键。
  Widget _starsRow(_Song s) {
    final int cur = _stars[s.fileName] ?? 0;
    final bool canRate = s.fileName.isNotEmpty;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List<Widget>.generate(5, (int i) {
        final int n = i + 1;
        final bool on = n <= cur;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: canRate
              ? () {
                  _rate(s, n);
                }
              : null,
          child: Padding(
            // 左右 2px / 上下 5px：把点击热区从 14px 撑到 18×24，手指才点得准
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
            // N11.4：换成定稿那枚圆角星（实心=点亮，双路径空心=未点亮），
            // 与播放页同一个素材，只是这里 14px。
            child: _ic(on ? 'star_full' : 'star_empty', 14,
                on ? pt.accent : pt.starOff),
          ),
        );
      }),
    );
  }

  Widget _songList() {
    // N7：列表吃的是**过滤后的可见列表**，不是 _songs 本身。
    final List<_Song> vis = _visList();
    return ListView.builder(
      // N11：**去掉分隔线**。每行自带 12px 上下内边距呼吸，
      // 满屏横线是最典型的「无意义火花线」——装饰必须强化品牌，否则不加。
      // N11.5：底部留白 8 → 128（底栏 120 + 8）。底栏已改为浮层，末行必须能
      //        完全滚出腰封 —— 否则滚到底的歌永远差最后一行看不见。
      padding: const EdgeInsets.only(bottom: 128),
      itemCount: vis.length,
      itemBuilder: (BuildContext c, int i) {
        final _Song m = vis[i];
        final bool playing = _isPlaying(m); // N7：比对象，不比下标
        return InkWell(
          // N10：长按 = 「不再显示」。
          // 把「移除」这种不可撤销感的操作放长按，和「短按播放」分开 —— 避免误触。
          onLongPress: () {
            _showSongMenu(m);
          },
          onTap: () {
            // N7：先映射回 _songs 的**真实下标**再播。
            // 🔴 直接 _play(i) 会播「全库第 i 首」＝ 完全不相干的歌（不报错，静默播错）
            final int ri = _realIndex(m);
            if (ri >= 0) _play(ri);
            _searchFocus.unfocus(); // 收起键盘，别挡住播放条
          },
          child: Stack(
            children: <Widget>[
              Container(
                // N11.4：正在播放 = **s1 面板底（通栏）+ 左侧 2px 赭石竖线**。
                // 底色不再收在 20 内边距里，而是出血到屏幕两边 —— 内容仍对齐 20。
                // 圆角也去掉了：通栏的色块带圆角会变成「卡片」，而这是腰封。
                decoration: playing ? BoxDecoration(color: pt.panel) : null,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  children: <Widget>[
                    // N11：封面 40px（N10 是 48）—— 字升到 17 之后，
                    // 封面再占 48 会把曲名挤到 8 个字以内。
                    _cover(m),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            m.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: TS.base,
                              fontFamily: FT.serif, // N11.4：宋体曲名
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: playing ? pt.accentSoft : pt.text,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            m.artist.isEmpty ? '未知歌手' : m.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: TS.xs,
                              color: pt.muted,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // 右组：时长在上、星级在下（**两行**，不是一行）。
                    //
                    // 为什么不是预览里那种「时长 + 星」并排一行：393dp 上并排要占
                    // 137px，曲名只剩 ~126px（约 7 个汉字）——「能扫读」是
                    // Design Context 的硬约束（通勤晃动场景），宁可牺牲一点整洁。
                    // 两行只占 100px，曲名拿到 163px。
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        // N11.4：数字走 Manrope Light 14（含 tnum）。
                        // 不用 SpaceGrotesk 了：那个只有 700 一档，比宋体曲名还重。
                        Text(
                          m.dur,
                          style: TextStyle(
                            fontSize: TS.num,
                            fontFamily: FT.num,
                            fontWeight: FontWeight.w300,
                            color: pt.muted,
                            height: 1.2,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures()
                            ],
                          ),
                        ),
                        const SizedBox(height: 2),
                        _starsRow(m), // N6：5 颗可点的星
                      ],
                    ),
                  ],
                ),
              ),
              if (playing)
                Positioned(
                  left: 0,
                  top: 10,
                  bottom: 10,
                  child: Container(width: 2, color: pt.accent),
                ),
            ],
          ),
        );
      },
    );
  }

  // ===== N10：列表封面 =====

  /// 有封面用封面，没封面用兜底色块。
  ///
  /// `QueryArtworkWidget` 的 `id` 是必填 int（MediaStore 歌曲 id）——
  /// 这就是 `_Song` 必须有 id 字段的原因：没有它，封面取不出来。
  ///
  /// `size: 160` 是**解码尺寸**：列表只显示 40dp，压到 160 省内存也省电
  /// （战略层：省电优先；40dp 在 3x 屏上也才 120px，160 够用）。
  Widget _cover(_Song m) {
    // N11.2：随包封面优先（内嵌封面那 28 首仍然走下面的 QueryArtworkWidget）
    final String? asset = coverAssetOf(m, _coverIndex);
    if (asset != null) {
      return SizedBox(
        width: 40,
        height: 40,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Image.asset(
            asset,
            width: 40,
            height: 40,
            fit: BoxFit.cover,
            // 图丢了也不能白块：回落生成色块
            errorBuilder: (BuildContext c, Object e, StackTrace? st) =>
                _coverFallback(m),
          ),
        ),
      );
    }
    return SizedBox(
      width: 40,
      height: 40,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: QueryArtworkWidget(
          id: m.id,
          type: ArtworkType.AUDIO,
          artworkWidth: 40,
          artworkHeight: 40,
          artworkBorder: BorderRadius.circular(4),
          artworkFit: BoxFit.cover,
          artworkQuality: FilterQuality.medium,
          quality: 70,
          size: 160,
          keepOldArtwork: true,
          nullArtworkWidget: _coverFallback(m),
        ),
      ),
    );
  }

  /// 没有内嵌封面的歌（flac 很常见，110 首里占 75%）：文件名 hash → 暖色块 + 首字。
  ///
  /// N11 改法：不再用「6 个挑过的固定色」，而是**锁死色域的生成色**——
  /// 色相 18°–62°、彩度 22–30%、明度 26–32%。
  /// 目的：110 首混排时**能互相区分，但绝不跳出整体调性**。
  /// （impeccable："As you move toward white or black, reduce chroma"；
  ///   走查报告「生成色块收敛」条已核过。）
  Widget _coverFallback(_Song m) {
    final Color bg = _coverColor(m);
    return Container(
      width: 40,
      height: 40,
      color: bg,
      alignment: Alignment.center,
      child: Text(
        _firstChar(m.title),
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: Color(0xFFEDE6DA),
        ),
      ),
    );
  }

  // N11：`_coverColor` / `_firstChar` / `_hash` 已提到文件顶层的公共函数 ——
  // 播放页的图版（_NowPlayingPage）也要用同一套色，写在类里就跨不过去了。

  /// N11.4：底部转盘播放条（§8.2 视觉 + §12 手势）。
  ///
  /// 旧的「曲名+歌手+箭头+橙圆键」腰封在本节点退役 —— 播放/暂停改由唱针承担
  /// （§12 三块热区），曲名/歌手挪到转盘左侧，不再常驻橙色主键。
  /// 为什么包一层 StreamBuilder：playing 决定唱臂姿态（针落盘面=播放 /
  /// 垂放=暂停），播放状态可能来自通知栏/锁屏，必须跟着 playerStateStream 走，
  /// 只吃本页 setState 会出现「声音暂停了、唱臂还搭在盘上」。
  Widget _dockBar() {
    final _Song? s =
        (_index >= 0 && _index < _songs.length) ? _songs[_index] : null;
    return StreamBuilder<PlayerState>(
      stream: _player.playerStateStream,
      builder: (BuildContext c, AsyncSnapshot<PlayerState> snap) {
        final bool playing = snap.data?.playing ?? false;
        return _DockBar(
          song: s,
          playing: playing && s != null,
          mode: _mode,
          coverIndex: _coverIndex,
          onTogglePlay: _togglePlay,
          onNext: _next,
          onPrev: _prev,
          onOpenPage: _openNowPlaying,
          onCycleMode: _cyclePlayMode,
          onEject: _ejectDisc,
        );
      },
    );
  }

  /// N10：点曲名区 → 打开全屏「正在播放」页。
  /// 系统返回（返回键 + 安卓边缘返回手势）由 Navigator 自动接管，不写额外手势 ——
  /// 下滑返回是 iOS 习惯，且在安卓上会和封面区的滑动误触。
  void _openNowPlaying() {
    if (_index < 0 || _index >= _songs.length) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext c) => _NowPlayingPage(
          player: _player,
          songs: _songs,
          stars: _stars,
          // _rate / _next / _prev / _setSleep 内部各自会 setState，这里不要再包一层
          // —— 嵌套 setState 虽不崩，但纯属冗余，还容易让人误以为外面这层才是关键。
          onRate: _rate,
          onNext: _next,
          onPrev: _prev,
          onSleep: _setSleep,
          // N11 追加：播放模式三档（顺序 / 随机 / 单曲循环）
          mode: _mode,
          onCycleMode: _cyclePlayMode,
          coverIndex: _coverIndex,
          starsRev: _starsRev,
        ),
      ),
    );
  }

  /// 睡眠定时：到点**直接停**。
  /// （十一拍板：不做「播完当前曲再停」—— 人睡着了不需要优雅收尾，
  ///   没睡着会自己再设定时；直接停还更省电。）
  Timer? _sleepTimer;

  void _setSleep(int minutes) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (minutes <= 0) {
      _toast('已取消定时');
      return;
    }
    _sleepTimer = Timer(Duration(minutes: minutes), () {
      // 定时停止 = 事实上的取盘：同样要落 _ejected 闸门，
      // 否则 stop() 后 currentIndexStream 吐旧下标会把 _index 写回去，
      // 底栏转盘自己又把已停的唱片「装回来」（与 _ejectDisc 同一个坑）。
      _ejected = true;
      _player.stop();
      if (mounted) {
        setState(() {
          _index = -1;
        });
      }
      _toast('定时到了，已停止播放');
    });
    _toast('$minutes 分钟后停止播放');
  }
}

// ============================================================================
//  N11.4：正在播放（全屏页）—— **双版本**（黑胶版 / 卡片版，左右划切换）
//
//  版本 A「黑胶版」= play_v2_render.html + 播放页_v34_缩小.png：
//    真实黑胶照片铺底、封面 Ø236 圆心 (43,52)、曲名右对齐 361（§14）。
//  版本 B「卡片版」= 播放页_N11.4_终稿.png（坐标按图像素量取）：
//    模糊封面铺底 + 方形封面 329 圆角 20 顶 88 + 左对齐曲名 + 同一套底部控件。
//
//  切换：自绘左右划（阈值 24dp、越过后 1:1 跟手、轻微视差）；
//  偏好存 SharedPreferencesAsync['playViewVersion']，默认 0=黑胶版。
//  **两版共用同一套播放状态**（同一个 player/回调），切版本不停歌。
//
//  🔴 本页三条硬纪律（不要回退）：
//   1) **不设返回控件**（§13.2）——顶栏整条删除，返回只靠系统返回键/侧滑。
//   2) 黑胶版**不叠加空气光束/彩虹层**（§14.2）——一加就发白，光只在物体表面。
//   3) 照片必须**四边渐隐到纯黑**（2026-12-08 验收圈出的色差问题）：
//      照片暗部偏暖褐，与 #0A0908 直接接壤会留一条暖色竖带（在 x=361 竖缝处）。
//      修法见 [_vinylScene] 的渐隐条注释（为什么不用径向渐变也写在那里）。
//
//  旋转（黑胶版）：**只转封面层**，照片底图静止 —— 照片自带唱臂，
//  整图一转唱臂也跟着转就不真实了（唱片转、唱臂不动）。见 [_SpinCover]。
//
//  坐标系 = 整块屏幕 393×851（状态栏 24 也算在内），**不用 SafeArea**：
//  设计稿所有 y 值都从屏幕顶真零点起算（计时图标 top:32 = 状态栏之下 8px）。
// ============================================================================
class _NowPlayingPage extends StatefulWidget {
  const _NowPlayingPage({
    required this.player,
    required this.songs,
    required this.stars,
    required this.onRate,
    required this.onNext,
    required this.onPrev,
    required this.onSleep,
    required this.mode,
    required this.onCycleMode,
    required this.coverIndex,
    required this.starsRev,
  });

  final AudioPlayer player;
  final List<_Song> songs;
  final Map<String, int> stars;
  final void Function(_Song, int) onRate;
  final void Function() onNext;
  final void Function() onPrev;
  final void Function(int) onSleep;

  /// N11 追加：播放模式（可监听）+ 切换回调。
  /// 模式本身住在 `_LibraryPageState`（要持久化、要重建队列后重设），
  /// 这里只订阅显示、点击转发 —— 播放页不持有任何播放状态。
  final ValueListenable<_PlayMode> mode;
  final VoidCallback onCycleMode;

  /// N11.2：随包封面索引（由曲库页读好传进来，播放页自己不再读 assets）
  final Map<String, String> coverIndex;

  /// N11.4：评分脏标记 —— 曲库页改分后靠它把本页叫醒
  final ValueListenable<int> starsRev;

  @override
  State<_NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends State<_NowPlayingPage>
    with SingleTickerProviderStateMixin {
  /// 页面偏好：0 = 黑胶版（默认）/ 1 = 歌词版 / 2 = 卡片版。
  /// 键名写死是因为它会进用户手机的持久化层 —— 换名 = 老用户的选择静默丢失。
  static const String _kPlayViewKey = 'playViewVersion';

  int _ver = 0;
  bool _ready = false; // 偏好读完才搭切换层，避免「先 0 再跳 X」的闪跳

  /// 页面切换进度：0 = 黑胶 / 1 = 歌词 / 2 = 卡片。
  ///
  /// 为什么不用 PageView：它的激活阈值锁死在手势 slop（≈18dp），需求要 **24dp**；
  /// 而且 PageView 切走会卸载离屏页（封面旋转就得靠 keep-alive 续命）。
  /// 自绘切换 = 阈值自己说了算、三页常驻不卸载、还能做轻微视差。
  /// N11.7：两页 → 三页，控制器上界放到 2。
  late final AnimationController _swap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 0,
    upperBound: 2,
  );
  double _swapStart = 0; // 手势起点的 _swap.value
  double _swapAcc = 0; // 本次手势累计横移（24dp 阈值就看它）

  // ---- N11.7 歌词状态 ----
  /// null = 还在读；空列表不会出现（读不到就落兜底词）。
  List<_Lyric>? _lyrics;
  bool _lyricsTimed = false; // 有时间轴才做高亮与跟随
  String _lyricsKey = ''; // 已加载的歌曲文件路径（换歌重读的判据）
  int _curLine = -1;
  final ScrollController _lyricsCtl = ScrollController();
  final Map<int, GlobalKey> _lineKeys = <int, GlobalKey>{};
  bool _followPaused = false; // 用户手动滚过 → 暂停自动跟随
  int _followGen = 0; // 恢复跟随的延时令牌（防旧计时器抢跑）
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<int?>? _idxSub;

  @override
  void initState() {
    super.initState();
    _loadVer();
    // N11.7：换歌就重读歌词（currentIndexStream 是广播流，StreamBuilder 也在听，互不影响）
    _idxSub = widget.player.currentIndexStream.listen(_syncLyrics);
    _posSub = widget.player.positionStream.listen(_onPosition);
  }

  @override
  void dispose() {
    _idxSub?.cancel();
    _posSub?.cancel();
    _lyricsCtl.dispose();
    _swap.dispose();
    super.dispose();
  }

  Future<void> _loadVer() async {
    int v = 0;
    try {
      final String? s = await SharedPreferencesAsync().getString(_kPlayViewKey);
      if (s == '1') v = 1;
      if (s == '2') v = 2;
    } catch (e) {
      v = 0; // 读不到就默认黑胶版，绝不因此白屏
    }
    if (!mounted) return;
    setState(() {
      _ver = v;
      _swap.value = v.toDouble(); // 直接落位，不做入场动画
      _ready = true;
    });
  }

  Future<void> _saveVer() async {
    try {
      await SharedPreferencesAsync().setString(_kPlayViewKey, '$_ver');
    } catch (e) {
      // 存不下不致命：下次打开回默认版
    }
  }

  // ---- 页面切换手势：阈值 24dp，越过后 1:1 跟手（§需求「阈值 24dp，跟手」）----
  void _onSwapStart(DragStartDetails d) {
    _swapStart = _swap.value;
    _swapAcc = 0;
  }

  void _onSwapUpdate(DragUpdateDetails d) {
    _swapAcc += d.delta.dx;
    // 前 24dp 是「确认手势」，不推动页面；越过之后手指走多少页面走多少。
    // （不用 num.clamp：它返回 num，赋 double 要强转 —— 两条 if 更直白。）
    final double beyond = _swapAcc.abs() - 24;
    if (beyond <= 0) return;
    final double w = MediaQuery.of(context).size.width;
    // 左划（acc<0）往后一页（黑胶→歌词→卡片）；右划往回
    final double dir = _swapAcc < 0 ? 1.0 : -1.0;
    double v = _swapStart + dir * beyond / w;
    if (v < 0) v = 0;
    if (v > 2) v = 2;
    _swap.value = v;
  }

  void _onSwapEnd(DragEndDetails d) {
    final double vx = d.velocity.pixelsPerSecond.dx;
    final double v = _swap.value;
    // 快甩按方向定页（补半页余量，避免「划得很快但仍停在原页」）；
    // 慢慢拖要过半才换 —— 两种手感都照顾到。
    int target;
    if (vx.abs() > 400) {
      target = vx < 0 ? (v + 0.2).ceil() : (v - 0.2).floor();
    } else {
      target = v.round();
    }
    if (target < 0) target = 0;
    if (target > 2) target = 2;
    _swap.animateTo(
      target.toDouble(),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
    if (target != _ver) {
      _ver = target;
      _saveVer();
    }
  }

  // ========================================================================
  //  N11.7：歌词读取 / 定位 / 跟随
  // ========================================================================

  Future<void> _syncLyrics(int? i) async {
    if (i == null || i < 0 || i >= widget.songs.length) return;
    final _Song s = widget.songs[i];
    if (s.data == _lyricsKey) return;
    _lyricsKey = s.data;
    setState(() {
      _lyrics = null;
      _lyricsTimed = false;
      _curLine = -1;
    });
    List<_Lyric>? got;
    try {
      final Uint8List? head = await compute(_readLyricsHead, s.data);
      if (head != null) {
        got = _parseFlacLyrics(head) ?? _parseId3Lyrics(head);
      }
    } catch (_) {
      got = null; // 解析失败与「没有歌词」同等对待：走兜底，不弹错
    }
    if (!mounted || _lyricsKey != s.data) return; // 期间换歌了，丢弃这次结果
    final bool timed = got != null && got.isNotEmpty && got.first.ms >= 0;
    final List<_Lyric> show = (got == null || got.isEmpty) ? _fallbackLyrics() : got;
    setState(() {
      _lyrics = show;
      _lyricsTimed = timed;
      _curLine = timed ? 0 : -1;
      _lineKeys.clear();
      _followPaused = false;
    });
    if (timed) _afterFrameScroll(0, jump: true);
  }

  void _onPosition(Duration d) {
    final List<_Lyric>? ls = _lyrics;
    if (ls == null || !_lyricsTimed || ls.isEmpty) return;
    int idx = 0;
    for (int i = 0; i < ls.length; i++) {
      if (ls[i].ms <= d.inMilliseconds) {
        idx = i;
      } else {
        break;
      }
    }
    if (idx == _curLine) return;
    setState(() => _curLine = idx);
    if (!_followPaused) _afterFrameScroll(idx);
  }

  void _afterFrameScroll(int idx, {bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final BuildContext? c = _lineKeys[idx]?.currentContext;
      if (c == null) return;
      Scrollable.ensureVisible(
        c,
        alignment: 0.42, // 当前行落在视口 42% 处（网易云同款位置）
        duration: jump ? Duration.zero : const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    });
  }

  GlobalKey _lineKey(int i) => _lineKeys.putIfAbsent(i, () => GlobalKey());

  @override
  Widget build(BuildContext context) {
    final PopTheme pt = PopThemeScope.of(context);
    return Scaffold(
      backgroundColor: pt.ink,
      body: StreamBuilder<int?>(
        stream: widget.player.currentIndexStream,
        builder: (BuildContext c, AsyncSnapshot<int?> snap) {
          final int i = snap.data ?? widget.player.currentIndex ?? 0;
          if (widget.songs.isEmpty || i < 0 || i >= widget.songs.length) {
            return const SizedBox.shrink();
          }
          final _Song s = widget.songs[i];
          // playing 两个版本都要用（黑胶版封面旋转），放最外层订阅一次即可
          return StreamBuilder<PlayerState>(
            stream: widget.player.playerStateStream,
            builder: (BuildContext c2, AsyncSnapshot<PlayerState> ps) {
              final bool playing = ps.data?.playing ?? false;
              if (!_ready) return const SizedBox.shrink();
              // 自绘三页切换（不是 PageView）：24dp 阈值自己控、三页常驻不卸载。
              // N11.7：黑胶(0) → 歌词(1) → 卡片(2)，位移 = (i - t)·w。
              // 轻微视差 = 相邻页比主驱动慢半拍（正弦偏移 18px，|i-t|=0/1 两端精确归零，
              // 静止时不会露出半张页）。
              return GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: _onSwapStart,
                onHorizontalDragUpdate: _onSwapUpdate,
                onHorizontalDragEnd: _onSwapEnd,
                child: AnimatedBuilder(
                  animation: _swap,
                  builder: (BuildContext c3, Widget? _) {
                    final double w = MediaQuery.of(c3).size.width;
                    final double t = _swap.value;
                    return Stack(
                      children: <Widget>[
                        _pageAt(0, t, w, s, playing, pt),
                        _pageAt(1, t, w, s, playing, pt),
                        _pageAt(2, t, w, s, playing, pt),
                      ],
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  // ========================================================================
  //  三页共用的位移壳
  // ========================================================================

  /// 第 i 页在进度 t 时的位置：`(i - t)·w`，相邻页再叠 18px 正弦视差。
  /// ClipRect 是页面级保险丝（N11.6 的模糊溢出就是没裁漏到隔壁页的）。
  Widget _pageAt(int i, double t, double w, _Song s, bool playing, PopTheme pt) {
    final double frac = (t - i).abs();
    final double px =
        frac < 1 ? 18 * math.sin(math.pi * frac) * (i > t ? 1 : -1) : 0;
    final Widget page = switch (i) {
      0 => _vinylVersion(s, playing, pt),
      1 => _lyricsVersion(s, pt),
      _ => _cardVersion(s, pt),
    };
    return Transform.translate(
      offset: Offset((i - t) * w + px, 0),
      child: ClipRect(child: page),
    );
  }

  // ========================================================================
  //  版本 A：黑胶版（§14）
  // ========================================================================

  Widget _vinylVersion(_Song s, bool playing, PopTheme pt) {
    return Stack(
      children: <Widget>[
        Positioned.fill(child: _vinylScene(s, playing, pt)),
        _clock(pt),
        Positioned(
          left: 32,
          right: 32,
          // §4：播放键底 ↔ 屏底 56（44 + 12 手势区）。控件是最后一行，
          // 整列从 bottom:56 往上涨，曲名顶自然落在 ≈475（终稿 475±2）。
          bottom: 56,
          child: _bottom(s, pt),
        ),
      ],
    );
  }

  /// §14.2：盘面 = 真实黑胶照片（掠射光/沟槽/盘边阴影都在照片里）。
  ///
  /// 🔴 N11.5 实测修正：**盘心不在 (100,25)**。照片 658×1407 里，红色纸质标签的
  /// 圆心与轴孔质心都实测在 **(56,36)**（RANSAC 圆拟合 1301/2995 内点 + 孔洞质心
  /// 两法互证，误差 ≤4px）。N11.4 照设计稿的假坐标摆片 ⇒ 盘心实际落屏幕 (17.7,60.2)，
  /// 而封面/中心孔钉在 (43,52)：**横差 25dp、纵差 8dp —— 这就是「唱片和封面不同心」**，
  /// 也是截图里那圈红边（照片自带的 Ø≈274dp 纸质标签从 Ø236 封面底下露出来）的来历。
  /// 设计稿 `play_v2_template.html` 同错（CSS 盘心落 (35,15)、封面钉 (43,52)），
  /// 只是 456 的大封面把标签全盖住，看不出来 —— 错被尺寸掩盖了而已。
  ///
  /// 现在：照片按实测盘心 (56,36) 反算左上角，钉到屏幕 (43,52)；封面 Ø456 同心；
  /// 照片自带轴孔（Ø≈20dp）与画的 Ø22 孔重合，不再出现「双孔」。
  /// 目标：盘心落屏幕 (43,52)、半径 ≈380 ⇒ scale ≈0.57，盘底 y≈434。
  /// 硬约束「盘底不越过 y=470」（§14.2）——434 < 470 ✓。
  ///
  /// 定位为什么用 `Transform.scale(alignment: topLeft)` + `Positioned`：
  /// BoxFit 只会铺满/居中/缩放，没法把照片里的指定点钉到屏幕上的指定点；
  /// 锚在左上角缩放后平移量就是一行减法（N11.5 口径：照片盘心 (56,36)
  /// × 0.57 = (31.92,20.52)，要钉到 (43,52) ⇒ 左上角落 (43−31.92, 52−20.52)
  /// = (11.08,31.48)），注释里能直接验算。
  ///
  /// 🔴 色差修正（验收圈出）：照片暗部偏暖褐，与 #0A0908 接壤处有一条暖色竖带
  /// （N11.5 位移后：照片右缘 x≈386、下缘 y≈834）。修法 = 四边**线性渐隐**到纯黑。
  /// 为什么不用交接里给的径向渐变样例：盘心钉在左上 (43,52)，照片的边在右下 ——
  /// 以屏幕中心为心的径向，要么吃不到右缝（缝离中心 180，封面离中心 290），
  /// 要么把封面一起吃掉。边缘渐隐条各管各的边：不碰盘面/封面，缝照样抹干净。
  Widget _vinylScene(_Song s, bool playing, PopTheme pt) {
    const double kScale = 0.57;
    const double kPhotoW = 658;
    const double kPhotoH = 1407;
    // N11.5：照片里的**真实**盘心（红标签圆心 + 轴孔质心实测），不是 (100,25)
    const double kDiscX = 56;
    const double kDiscY = 36;
    const double kCenterX = 43;
    const double kCenterY = 52;
    const double kCoverD = 456; // N11.5：236 → 456（屏宽 116%，回到设计稿口径）
    const double kLeft = kCenterX - kDiscX * kScale;
    const double kTop = kCenterY - kDiscY * kScale;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // 底色 = 照片自己的底色 #0A0908（不是 pt.ink）——渐隐的终点必须和它一致
        const ColoredBox(color: Color(0xFF0A0908)),
        Positioned(
          left: kLeft,
          top: kTop,
          child: Transform.scale(
            scale: kScale,
            alignment: Alignment.topLeft,
            child: Image.asset(
              'assets/vinyl_ref.webp',
              width: kPhotoW,
              height: kPhotoH,
              fit: BoxFit.none,
              filterQuality: FilterQuality.medium,
              // 图缺失也不能留白洞：回落到暗环境底色，页面照常可用
              errorBuilder: (BuildContext c, Object e, StackTrace? st) =>
                  const SizedBox(
                width: kPhotoW,
                height: kPhotoH,
                child: ColoredBox(color: Color(0xFF0A0908)),
              ),
            ),
          ),
        ),
        // ---- 四边渐隐条（透明 → #0A0908，终点精确压在照片边缘上）----
        // N11.5：照片右移 25dp 后右缘到 x≈386，渐隐条随之右移（否则会把盘面提前抹黑）
        // 右：331..386 的条，0.89 处全实（331 + 0.89×62 ≈ 386）
        Positioned(
          left: 331,
          right: 0,
          top: 0,
          bottom: 0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: const <Color>[Color(0x000A0908), Color(0xFF0A0908)],
                stops: const <double>[0, 0.89],
              ),
            ),
          ),
        ),
        // 下：照片下缘随盘心上移到 y≈834 → 762..834 的条，0.80 处全实
        Positioned(
          left: 0,
          right: 0,
          top: 762,
          bottom: 0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: const <Color>[Color(0x000A0908), Color(0xFF0A0908)],
                stops: const <double>[0, 0.80],
              ),
            ),
          ),
        ),
        // 上：照片上缘随盘心上移到 y≈31.5（这块基本被封面盖住，渐隐只是兜底防缝）
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 92,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: const <Color>[
                  Color(0xFF0A0908),
                  Color(0xFF0A0908),
                  Color(0x000A0908),
                ],
                stops: const <double>[0, 0.34, 1],
              ),
            ),
          ),
        ),
        // 封面 Ø456，圆心同心 (43,52)（N11.5：236→456，且按实测盘心对位后才真同心）
        //
        // 🔴 顺序必须是「先裁圆、再转这张圆的」：方块图绕中心转 45° 时，边会缩进
        //    r/√2 ≈ 161dp，圆边就露出一圈空洞。N11.4 写成「先转方块、再裁圆」，
        //    是潜伏的露边 bug —— 这里把 ClipOval 放进 _SpinCover 里面。
        // 层级（自下而上）：旋转的圆封面 → 压暗/光影（**不转**：灯钉在场景里）→ 中心孔。
        Positioned(
          left: kCenterX - kCoverD / 2,
          top: kCenterY - kCoverD / 2,
          child: SizedBox(
            width: kCoverD,
            height: kCoverD,
            child: ClipOval(
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: _SpinCover(
                      playing: playing,
                      // N11.5：压暗/降饱和/提对比 —— 设计稿 .cover img 的 CSS filter 等价物
                      // （brightness .62 → saturate .80 → contrast 1.06，三条已乘进一个矩阵）
                      child: ClipOval(
                        child: ColorFiltered(
                          colorFilter: const ColorFilter.matrix(kCoverGrade),
                          child: _cover(s, kCoverD),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: CustomPaint(painter: const _CoverShadePainter()),
                  ),
                ],
              ),
            ),
          ),
        ),
        // 中心孔 Ø22：#080706 + 1px rgba(237,230,218,0.16) 描边（§14.1）。
        // 孔是「轴」，不跟着封面转 —— 转的是唱片，轴不动。
        Positioned(
          left: kCenterX - 11,
          top: kCenterY - 11,
          child: Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(
              color: Color(0xFF080706),
              shape: BoxShape.circle,
              border: Border.fromBorderSide(
                BorderSide(color: Color(0x29EDE6DA), width: 1),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 下半页（黑胶版）：曲名 / 歌手 / 星级行 / 进度条 / 时间码 / 控件。
  /// 顺序是定稿写死的（§14）：**曲名在最上、控件在最下**，整列从下往上锚定。
  Widget _bottom(_Song s, PopTheme pt) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // 曲名：宋体 40 / w700 / 行高 1.22，右对齐到 361。
        // dx=-1.5 是 §6 光学补偿（CJK 字形自带侧边距，盒子对齐 ≠ 视觉对齐）。
        Transform.translate(
          offset: const Offset(-1.5, 0),
          child: Text(
            s.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: TS.xl,
              fontFamily: FT.serif,
              fontWeight: FontWeight.w700,
              height: 1.22,
              letterSpacing: 0.9,
              color: pt.text,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          s.artist.isEmpty ? '未知歌手' : s.artist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.right,
          style: TextStyle(
            fontSize: TS.xs,
            color: pt.muted,
            letterSpacing: 0.6,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 70),
        _starsAndMode(s, pt, starDx: -3),
        const SizedBox(height: 32),
        _progress(s, pt),
        const SizedBox(height: 12),
        _times(s, pt),
        const SizedBox(height: 28),
        _controls(pt),
      ],
    );
  }

  // ========================================================================
  //  版本 B：卡片版（播放页_N11.4_终稿.png，坐标按图量取）
  // ========================================================================

  /// 版面量取口径（1081×2340 @2.75x → dp）：封面 32..361 × 88..416（329 方、
  /// 圆角 ≈20）；曲名墨迹顶 ≈449（盒顶 ≈442）；歌手盒顶 ≈502；星级行 ≈592；
  /// 滑轨 663..666；时间盒顶 ≈685；主键 727..795（底 56）。
  /// 位置全部按这张图硬锚，不走「间距令牌」——这张图就是坐标本身。
  Widget _cardVersion(_Song s, PopTheme pt) {
    return Stack(
      children: <Widget>[
        Positioned.fill(child: _blurBackdrop(s, pt)),
        _clock(pt),
        // 方形封面 329×329，圆角 20，左 32 顶 88（§5：状态栏 24 + 4a=64）
        Positioned(
          left: 32,
          top: 88,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(width: 329, height: 329, child: _cover(s, 329)),
          ),
        ),
        // 曲名：宋体 40 / w700，**左对齐**（与黑胶版相反，这是卡片版的身份特征）
        Positioned(
          left: 32,
          right: 32,
          top: 442,
          child: Text(
            s.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: TS.xl,
              fontFamily: FT.serif,
              fontWeight: FontWeight.w700,
              height: 1.22,
              letterSpacing: 0.9,
              color: pt.text,
            ),
          ),
        ),
        Positioned(
          left: 32,
          right: 32,
          top: 502,
          child: Text(
            s.artist.isEmpty ? '未知歌手' : s.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: TS.xs,
              color: pt.muted,
              letterSpacing: 0.6,
              height: 1.2,
            ),
          ),
        ),
        Positioned(
          left: 32,
          right: 32,
          top: 592,
          // 卡片版星从 x=32 起（图上墨迹左沿 32），不做黑胶版的 dx=-3 补偿
          child: _starsAndMode(s, pt, starDx: 0),
        ),
        Positioned(
          left: 32,
          right: 32,
          top: 658, // 12 高的进度盒：轨在盒内 +4.5 → 662.5..665.5（图上 663..666）
          child: _progress(s, pt),
        ),
        Positioned(
          left: 32,
          right: 32,
          top: 685,
          child: _times(s, pt),
        ),
        Positioned(
          left: 32,
          right: 32,
          bottom: 56, // §4：主键底 ↔ 屏底 56，与黑胶版同一口径
          child: _controls(pt),
        ),
      ],
    );
  }

  /// 卡片版背景：封面放大 → 高斯模糊 → 压一层暗（N10 的做法，零新依赖）。
  /// 遮罩 0.84 是 N10 实测过的：0.76 会把封面糊成一层灰雾，正文对比度站不住。
  /// 没封面时不糊一块纯色（纯属浪费解码），直接给页底色。
  ///
  /// 🔴 N11.6 修：**必须 ClipRect**。
  /// `ImageFiltered` 不裁边，`Transform.scale(1.4)` 又向外扩 20% —— 两者叠加，
  /// 这一层的实际绘制范围比自己的盒子大出「0.2×屏宽 + 3σ(78dp) ≈ 156dp」。
  /// 卡片版是叠在黑胶版**右边**、靠平移 (1-t)·w 藏在屏幕外的：t=0 时它的左边正好
  /// 压在屏幕右缘，于是这 156dp 的模糊溢出就漏到黑胶版脸上 ——
  /// 表现为右边缘一条彩色雾、把曲名/时间/循环图标糊淡（十一 12-11 报的「右侧很奇怪」）。
  /// N11.4 那首封面是暗调的，雾不显眼；《秋风》这张是亮黄绿，一换歌就露馅。
  /// 裁在自己盒子里 = 溢出物理上到不了隔壁页。
  Widget _blurBackdrop(_Song s, PopTheme pt) {
    final String? asset = coverAssetOf(s, widget.coverIndex);
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
            child: Transform.scale(
              scale: 1.4,
              child: asset != null
                  ? Image.asset(
                      asset,
                      fit: BoxFit.cover,
                      errorBuilder:
                          (BuildContext c, Object e, StackTrace? st) =>
                              Container(color: pt.ink),
                    )
                  : QueryArtworkWidget(
                      id: s.id,
                      type: ArtworkType.AUDIO,
                      artworkFit: BoxFit.cover,
                      artworkWidth: 480,
                      artworkHeight: 960,
                      size: 320, // 反正要糊掉，解码尺寸压小 —— 省内存省电
                      quality: 55,
                      keepOldArtwork: true,
                      nullArtworkWidget: Container(color: pt.ink),
                    ),
            ),
          ),
          Container(color: pt.ink.withOpacity(0.84)),
        ],
      ),
    );
  }

  // ========================================================================
  //  版本 C：歌词版（N11.7，十一 2026-12-11 定；参考网易云/QQ 的结构）
  //
  //  版面口径（393×851）：歌词视口 88..440（352 高、左右 32），
  //  下半整块沿用黑胶版的 `_starsAndMode/_progress/_times/_controls` ——
  //  星级以下的位置与另两页**逐像素相同**，只是把 40 号大标题换成一行 13 号身份条。
  //  为什么去掉大标题：这一版的版面主角是歌词，标题再占 40 号就两个主角。
  //  为什么不去掉身份条：三页横滑时用户得知道「这是哪首」，网易云也留。
  //
  //  字体：**正文一律系统思源黑体**，不用 SourceHanSerif。
  //  理由：包里那份宋体是 3MB 子集，字集只覆盖 UI 文案 + 曲库名 —— 歌词里的生字
  //  （比如「蒹葭」「溯洄」）不在子集里，用宋体就是一排豆腐块。规范第 2 节的
  //  「小字一律系统黑体」这条本来就容得下歌词。
  // ========================================================================

  static const double _lyrTop = 88;
  static const double _lyrH = 352;

  Widget _lyricsVersion(_Song s, PopTheme pt) {
    return Stack(
      children: <Widget>[
        // 纯 ink，不糊封面 —— 模糊背景是卡片版的身份；三版都糊就分不清谁是谁
        Positioned.fill(child: ColoredBox(color: pt.ink)),
        _clock(pt),
        Positioned(
          left: 32,
          right: 32,
          top: _lyrTop,
          height: _lyrH,
          child: _lyricsViewport(pt),
        ),
        Positioned(left: 32, right: 32, bottom: 56, child: _bottomCompact(s, pt)),
      ],
    );
  }

  Widget _lyricsViewport(PopTheme pt) {
    final List<_Lyric>? ls = _lyrics;
    if (ls == null) {
      return Center(
        child: Text(
          '载入歌词…',
          style: TextStyle(fontSize: TS.xs, color: pt.textLow, letterSpacing: 0.6),
        ),
      );
    }
    final bool timed = _lyricsTimed;
    final int extra = timed ? 0 : 1; // 兜底词末尾挂一行出处
    return Stack(
      children: <Widget>[
        NotificationListener<ScrollNotification>(
          onNotification: _onLyricScroll,
          child: ListView.builder(
            controller: _lyricsCtl,
            // 上下留白：有时间轴时 = 首/末行也能滚到 42% 锚点；
            // 无时间轴（诗经兜底）时贴顶起排 —— 一首诗要从头读，不该从中间开始。
            padding: EdgeInsets.only(
              top: timed ? _lyrH * 0.42 - 18 : 26,
              bottom: timed ? _lyrH * 0.58 : 40,
            ),
            // 整篇都建出来：Scrollable.ensureVisible 只认已经挂载的行
            cacheExtent: 4000,
            itemCount: ls.length + extra,
            itemBuilder: (BuildContext c, int i) {
              if (i >= ls.length) {
                return Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: Text(
                    kLyricFallbackSource,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: pt.textLow,
                      letterSpacing: 0.8,
                    ),
                  ),
                );
              }
              return _lyricRow(i, ls[i], pt);
            },
          ),
        ),
        // 上下渐隐：越远越淡，是这一页唯一的「装饰」，作用是把注意力锁在中段
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 56,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[pt.ink, pt.ink.withOpacity(0)],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 64,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: <Color>[pt.ink, pt.ink.withOpacity(0)],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 一行歌词。**高度随换行自然增长**（不做 itemExtent）—— 长句折行是常态，
  /// 固定行高会切字；居中靠 ensureVisible 的 alignment 0.42，不靠算偏移。
  Widget _lyricRow(int i, _Lyric l, PopTheme pt) {
    // 兜底词用空行分节（十一 12-11：「一句一行，像歌词」）——空行排成 12dp 呼吸
    if (l.text.isEmpty) {
      return Container(key: _lineKey(i), height: 12);
    }
    final bool timed = _lyricsTimed;
    final bool cur = timed && i == _curLine;
    final int d = (i - _curLine).abs();
    final double op = !timed
        ? 0.78
        : cur
            ? 1.0
            : (d == 1
                ? 0.55
                : d == 2
                    ? 0.30
                    : d == 3
                        ? 0.14
                        : 0.0);
    final Widget text = Text(
      l.text,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: cur ? 21 : 15,
        fontWeight: cur ? FontWeight.w700 : FontWeight.w400,
        height: cur ? 1.42 : 1.62,
        letterSpacing: 0.3,
        color: (cur ? pt.accent : pt.text).withOpacity(op),
      ),
    );
    return Container(
      key: _lineKey(i),
      padding: const EdgeInsets.symmetric(vertical: 9),
      // 点一句 = 跳到那句（网易云/QQ 都有；没有的话会被当成 bug）
      child: timed && l.ms >= 0
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () =>
                  widget.player.seek(Duration(milliseconds: l.ms)),
              child: text,
            )
          : text,
    );
  }

  bool _onLyricScroll(ScrollNotification n) {
    if (n is ScrollStartNotification && n.dragDetails != null) {
      // 手指一碰就交出主导权，滚完 3 秒再还给播放进度
      _followPaused = true;
      _followGen++;
    } else if (n is ScrollEndNotification && _followPaused) {
      final int gen = ++_followGen;
      Future<void>.delayed(const Duration(seconds: 3), () {
        if (!mounted || gen != _followGen) return;
        _followPaused = false;
        if (_lyricsTimed && _curLine >= 0) _afterFrameScroll(_curLine);
      });
    }
    return false;
  }

  /// 歌词版下段：身份条（13 号一行）+ 星级/进度/时间/控件。
  /// 间距与黑胶版**同一套数字**（70/32/12/28）—— 三页横滑时下半页不能跳。
  Widget _bottomCompact(_Song s, PopTheme pt) {
    final String line = s.artist.isEmpty ? s.title : '${s.title} · ${s.artist}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Transform.translate(
          offset: const Offset(-1.5, 0),
          child: Text(
            line,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: TS.xs,
              color: pt.muted,
              letterSpacing: 0.6,
              height: 1.2,
            ),
          ),
        ),
        const SizedBox(height: 70),
        _starsAndMode(s, pt, starDx: -3),
        const SizedBox(height: 32),
        _progress(s, pt),
        const SizedBox(height: 12),
        _times(s, pt),
        const SizedBox(height: 28),
        _controls(pt),
      ],
    );
  }

  // ========================================================================
  //  两版共用：封面 / 闹钟 / 星级 / 进度 / 时间 / 控件
  // ========================================================================

  /// 有随包封面用随包封面；没有就问 MediaStore；再没有用生成色块兜底。
  Widget _cover(_Song s, double size) {
    final String? asset = coverAssetOf(s, widget.coverIndex);
    if (asset != null) {
      return Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext c, Object e, StackTrace? st) =>
            _coverFallback(s),
      );
    }
    return QueryArtworkWidget(
      id: s.id,
      type: ArtworkType.AUDIO,
      artworkFit: BoxFit.cover,
      artworkWidth: size,
      artworkHeight: size,
      size: 600,
      quality: 90,
      keepOldArtwork: true,
      nullArtworkWidget: _coverFallback(s),
    );
  }

  /// 没封面（flac 很常见，110 首里 75%）：生成暖色块 + 大首字。
  /// 首字/配色与列表同一套（顶层 _firstChar / _coverColor），两处视觉同源。
  Widget _coverFallback(_Song s) {
    return Container(
      color: _coverColor(s),
      alignment: Alignment.center,
      child: Text(
        _firstChar(s.title),
        style: const TextStyle(
          fontSize: 70,
          fontWeight: FontWeight.w500,
          color: Color(0xFFE0D6C6),
        ),
      ),
    );
  }

  /// 右上计时图标（§14.1，两版同位置）。点击 = 睡眠定时 30 分钟，
  /// 计时沿用曲库页 _setSleep。
  ///
  /// 位置口径（§6）：`right:19.5 / top:32` 是 **22px 图标本身**的位置；
  /// 外面套 40×40 热区（中心与图标中心重合）只扩命中率、不动图标。
  /// 颜色用 pt.muted：安静的工具图标，不参与主色预算（§1）。
  Widget _clock(PopTheme pt) {
    return Positioned(
      right: 19.5 - 9,
      top: 32 - 9,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onSleep(30),
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          child: _assetIcon('clock', 22, pt.muted),
        ),
      ),
    );
  }

  /// 星级行（左）+ 模式图标（右，右线 361）。两版共用；
  /// [starDx] 是星级行的光学补偿（黑胶版 §6 要 -3，卡片版图上就是 32 不补）。
  /// 🔴 模式必须读 `mode` 这个 ValueListenable（§13.1）——它和列表底栏是
  ///    **同一份状态**，任一处切换另一处立刻跟着变。
  Widget _starsAndMode(_Song s, PopTheme pt, {double starDx = 0}) {
    return ValueListenableBuilder<int>(
      valueListenable: widget.starsRev,
      builder: (BuildContext c, int _, Widget? __) {
        return ValueListenableBuilder<_PlayMode>(
          valueListenable: widget.mode,
          builder: (BuildContext c2, _PlayMode m, Widget? ___) {
            final int cur = widget.stars[s.fileName] ?? 0;
            return Row(
              children: <Widget>[
                Transform.translate(
                  offset: Offset(starDx, 0),
                  child: Row(
                    children: List<Widget>.generate(5, (int k) {
                      // 星 22px + 四周 4px 热区 → 视觉间距正好 8（§14.1），热区 30×30
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => widget.onRate(s, k + 1),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: _assetIcon(
                            k < cur ? 'star_full' : 'star_empty',
                            22,
                            k < cur ? pt.accent : pt.starOff,
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onCycleMode,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: _assetIcon(m.iconAsset, 22, pt.muted),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// 进度条（§14.1）：高 3 / 底 #2E2A26 / 缓冲 #3A342D / 已走 #D4693C / 滑块 Ø12 #EDE6DA。
  ///
  /// 为什么不用 Slider：Slider 画不出「缓冲段」（效果图里 62% 那条），
  /// 而缓冲是判断「后面还会不会卡」的唯一线索。三段矩形 + 一个圆拇指 +
  /// 横拖/点按 seek，比魔改 SliderTheme 更短也更可控。
  Widget _progress(_Song s, PopTheme pt) {
    final int total = s.durMs > 0 ? s.durMs : 1;
    return StreamBuilder<Duration>(
      stream: widget.player.positionStream,
      builder: (BuildContext c1, AsyncSnapshot<Duration> ps) {
        return StreamBuilder<Duration>(
          stream: widget.player.bufferedPositionStream,
          builder: (BuildContext c2, AsyncSnapshot<Duration> bs) {
            final double fill =
                _pct01((ps.data ?? Duration.zero).inMilliseconds, total);
            final double buf =
                _pct01((bs.data ?? Duration.zero).inMilliseconds, total);
            return SizedBox(
              height: 12,
              child: LayoutBuilder(
                builder: (BuildContext c3, BoxConstraints bc) {
                  final double w = bc.maxWidth;
                  void seek(double dx) {
                    double t = dx / w;
                    if (t < 0) t = 0;
                    if (t > 1) t = 1;
                    widget.player
                        .seek(Duration(milliseconds: (t * total).round()));
                  }

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (TapUpDetails d) => seek(d.localPosition.dx),
                    onHorizontalDragUpdate: (DragUpdateDetails d) =>
                        seek(d.localPosition.dx),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 4.5,
                          height: 3,
                          child: ColoredBox(color: pt.line),
                        ),
                        Positioned(
                          left: 0,
                          top: 4.5,
                          height: 3,
                          width: w * buf,
                          child: const ColoredBox(color: Color(0xFF3A342D)),
                        ),
                        Positioned(
                          left: 0,
                          top: 4.5,
                          height: 3,
                          width: w * fill,
                          child: ColoredBox(color: pt.accent),
                        ),
                        Positioned(
                          left: w * fill - 6,
                          top: 0,
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: pt.text,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  /// 时间码：左=当前 / 右=总长，FT.num 14 / w300 / 等宽数字（播放时不能左右抖）。
  Widget _times(_Song s, PopTheme pt) {
    return StreamBuilder<Duration>(
      stream: widget.player.positionStream,
      builder: (BuildContext c, AsyncSnapshot<Duration> snap) {
        final int cur = (snap.data ?? Duration.zero).inMilliseconds;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            // §6：Manrope 自带 advance 边距 —— 左码 dx=-2.5 / 右码 dx=-4.2
            Transform.translate(
              offset: const Offset(-2.5, 0),
              child: _timeText(_mmss(cur), pt),
            ),
            Transform.translate(
              offset: const Offset(-4.2, 0),
              child: _timeText(_mmss(s.durMs), pt),
            ),
          ],
        );
      },
    );
  }

  Widget _timeText(String txt, PopTheme pt) {
    return Text(
      txt,
      style: TextStyle(
        fontSize: TS.num,
        fontFamily: FT.num,
        fontWeight: FontWeight.w300,
        height: 1.2,
        letterSpacing: 0.3,
        color: pt.muted,
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      ),
    );
  }

  /// 控件区（两版同一套）：上一首 64 / 主键 68 圆 #D4693C / 下一首 64，间距 34。
  /// 上/下首是次要操作（§7：80% 不透明度）；主键是全页唯一的赭石实心圆。
  Widget _controls(PopTheme pt) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        _skipBtn('prev', widget.onPrev, pt),
        const SizedBox(width: 34),
        StreamBuilder<PlayerState>(
          stream: widget.player.playerStateStream,
          builder: (BuildContext c, AsyncSnapshot<PlayerState> snap) {
            final bool playing = snap.data?.playing ?? false;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (playing) {
                  widget.player.pause();
                } else {
                  widget.player.play();
                }
              },
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: pt.accent,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  playing ? Icons.pause : Icons.play_arrow,
                  size: 36,
                  // 「挖空」成底色 —— 印刷感，不是系统感（沿袭 N10）
                  color: pt.ink,
                ),
              ),
            );
          },
        ),
        const SizedBox(width: 34),
        _skipBtn('next', widget.onNext, pt),
      ],
    );
  }

  Widget _skipBtn(String name, VoidCallback onTap, PopTheme pt) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 64,
        height: 64,
        child: Center(
          child: Opacity(
            opacity: 0.8, // §7：切歌是次要操作，80% 不透明度
            child: _assetIcon(name, 34, pt.text),
          ),
        ),
      ),
    );
  }
}

/// N11.4：封面旋转（**只转封面层**，黑胶版用）。
///
/// 为什么只转封面、不转整张照片：`assets/vinyl_ref.webp` 是整幅照片、
/// 里面**自带唱臂**（还有盘边阴影）。整图一转唱臂也跟着转 —— 那不真实：
/// 真实情况是唱片转、唱臂不动。封面是唱片的视觉主体，它转用户就能读出「在转」；
/// 照片底图静止，正好保住唱臂。
///
/// 转速 6~8s/圈，取 7s。**不要照搬 33⅓ 转**（1.8s/圈）——肉眼看着像故障。
/// 暂停/停止 = `stop()` 停在当前角位；再播 = `repeat()` 从该角位继续
/// （AnimationController.repeat 的模拟从 `_value` 起算、到顶回绕），
/// 所以「暂停不弹回」是天然成立的，不用另记角度。
class _SpinCover extends StatefulWidget {
  const _SpinCover({required this.playing, required this.child});

  final bool playing;
  final Widget child;

  @override
  State<_SpinCover> createState() => _SpinCoverState();
}

class _SpinCoverState extends State<_SpinCover>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );

  // 双版本切换现在是自绘 Stack（两版常驻、不卸载），keep-alive 暂时用不上 ——
  // 留着是**保险丝**：万一哪天换回 PageView/ListView 承载，离屏卸载会让
  // 封面旋转角跳回 0°（角是连续状态，不能跟着元素生命周期走）。
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_SpinCover old) {
    super.didUpdateWidget(old);
    if (old.playing != widget.playing) _sync();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  void _sync() {
    if (widget.playing) {
      _spin.repeat(); // 切歌不断：repeat 只看 playing，不挂钩 currentIndex
    } else {
      _spin.stop(); // 停在当前角位，不弹回
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // keep-alive 协议要求
    return AnimatedBuilder(
      animation: _spin,
      builder: (BuildContext c, Widget? _) {
        return Transform.rotate(
          angle: _spin.value * 2 * math.pi,
          child: widget.child,
        );
      },
    );
  }
}

/// N11.4：进度百分比 0..1。
/// 不用 `num.clamp` —— 它的静态返回类型是 num，赋给 double 要强转；
/// 两条 if 截断写法更直白，也让「总长为 0」这种边界一眼可见。
double _pct01(int ms, int total) {
  if (total <= 0 || ms <= 0) return 0.0;
  final double v = ms / total;
  return v > 1 ? 1.0 : v;
}

/// N11.4：统一图标入口（曲库页 _ic 的同源版本，提到顶层给播放页/底栏共用）。
/// 素材是 96×96 透明底纯白 PNG，靠 srcIn 染色 —— 零新依赖、形状一比一（§7）。
Widget _assetIcon(String name, double size, Color color) {
  return Image.asset(
    'assets/icons/$name.png',
    width: size,
    height: size,
    color: color,
    colorBlendMode: BlendMode.srcIn,
    filterQuality: FilterQuality.high,
    gaplessPlayback: true,
  );
}

// ============================================================================
//  N11.4：列表页底栏「转盘播放条」（§8.2 视觉定稿 + §12 手势定稿）
//
//  形状来源 `_交付/_播放页还原/dock_play.html`（A/B/C 三方案对比胜出的 B）：
//  容器 393×120 贴屏幕底（顶部 y=731）；**腰封本体从 y=791 起**（=黑胶圆心高度），
//  顶边 1px #232120 在唱片两侧做 R18 凹弧 —— 唱片看起来嵌进栏里。
//  「无圆角无投影」（§12.2）指的是腰封不是圆角卡片、不打投影；凹弧是轮廓的一部分。
//
//  三块热区（§12，与 hit_zones.html 标注一致，互不重叠）：
//   1 唱针：包围盒 (206,-6)+100×110（屏幕 y 726..836），与盘面重叠处**唱针优先**
//   2 唱片：圆心 (196.5,60) Ø120 —— 左划下一首 / 右划上一首（§12.1 条 2）/
//     长按取盘（§12.1 条 4）/ 单击进播放页
//   3 其余：单击进播放页；模式图标（44×44）从「跳页」里排除（§12.1 条 5）
//  手势优先级（§12）：长按 > 横向滑动 12dp > 单击。
//
//  ⚠️ 实现取舍（真机走查时重点核对）：
//   · 长按/滑动阈值走 Flutter 手势竞技场默认值（长按≈500ms、滑动≈18dp），
//     规范写的是 400ms / 12dp —— 差值不影响识别率，要精确再换单独 Timer+Listener。
//   · 切歌飞出/飞入（§12.1 的 280ms 甩出 + 320ms 共享元素）**未做**：
//     TODO(N11.4)：唱片沿划出方向甩出 1.2 屏宽 + 新封面从列表对应行飞入。
//     当前是「静态 + 直接切换」；接口已留在 _onDragEnd，等版面走查过了再补。
//   · 取盘飞出是**已实现**的（260ms AnimatedSlide）——「松手即丢弃」是硬需求。
// ============================================================================
class _DockBar extends StatefulWidget {
  const _DockBar({
    required this.song,
    required this.playing,
    required this.mode,
    required this.coverIndex,
    required this.onTogglePlay,
    required this.onNext,
    required this.onPrev,
    required this.onOpenPage,
    required this.onCycleMode,
    required this.onEject,
  });

  /// null = 空转盘态（§12.1）：托盘 + 「未选择歌曲」，唱臂垂放，模式图标隐藏
  final _Song? song;
  final bool playing;
  final ValueListenable<_PlayMode> mode;
  final Map<String, String> coverIndex;
  final VoidCallback onTogglePlay;
  final VoidCallback onNext;
  final VoidCallback onPrev;
  final VoidCallback onOpenPage;
  final VoidCallback onCycleMode;
  final VoidCallback onEject;

  @override
  State<_DockBar> createState() => _DockBarState();
}

class _DockBarState extends State<_DockBar>
    with SingleTickerProviderStateMixin {
  // ---- 唱针首次进入轻摆（§12.1 条 6）：暗示「这里可以点」 ----
  late final AnimationController _wiggleCtl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _wiggled = false;

  // ---- 取盘（§12.1 条 4）：长按跟手 → 松手就近飞出 → 空转盘 ----
  bool _lifted = false;
  Offset _drag = Offset.zero;
  bool _flying = false;
  Offset _fly = Offset.zero; // AnimatedSlide 单位 = 子件尺寸(120) 的倍数

  // ---- 唱针拨动（§12：拖到盘面=播放、拖离=暂停）----
  bool _armDrag = false;
  bool _armDragOnDisc = false;
  Offset _dragStart = Offset.zero;

  // 局部坐标（393×120 容器；屏幕 y = 局部 y + 731）
  static const double _discLeft = 136.5; // 圆心 196.5 − 60
  static const double _discTop = 0; // 圆心 y=60，盘底与屏底齐平
  static const double _discSize = 120;
  static const Offset _discCenter = Offset(196.5, 60);
  static const double _discR = 60;
  static const Rect _armZone =
      Rect.fromLTRB(206, -6, 306, 104); // §12 唱针包围盒 ≈100×110
  static const Rect _modeZone =
      Rect.fromLTRB(337, 68, 381, 112); // 模式键 44×44（right:12 bottom:8）

  @override
  void initState() {
    super.initState();
    if (widget.song != null) _startWiggle();
  }

  @override
  void didUpdateWidget(_DockBar old) {
    super.didUpdateWidget(old);
    // 「首次进入」= 第一次有唱片可显示（空转盘点歌回来也摆一次，当复位暗示）
    if (old.song == null && widget.song != null && !_wiggled) {
      _startWiggle();
    }
  }

  @override
  void dispose() {
    _wiggleCtl.dispose();
    super.dispose();
  }

  void _startWiggle() {
    _wiggled = true;
    // 一个来回就够（sin 映射 0→+3°→0）；摆多了像故障不像提示
    _wiggleCtl.forward(from: 0);
  }

  // ---- 手势：判定优先级 长按 > 横划 > 单击（§12）----
  // 全部走**同一个** GestureDetector，命中归属在回调里按坐标分派 ——
  // 拆成几个叠放的 Detector 会让手势竞技场互相吞事件（§12 风险 2/4 就是这类坑）。

  void _onTapUp(TapUpDetails d) {
    if (widget.song == null) return; // 空态点任意处不跳页（§12）
    if (_armZone.contains(d.localPosition)) {
      widget.onTogglePlay();
      return;
    }
    if (_modeZone.contains(d.localPosition)) {
      widget.onCycleMode(); // 模式图标**不**跳页（§12.1 条 5）
      return;
    }
    widget.onOpenPage();
  }

  void _onDragStart(DragStartDetails d) {
    _dragStart = d.localPosition;
    _armDrag = _armZone.contains(d.localPosition);
    // 先按「起点在不在盘上」初始化，后续 _onDragUpdate 会跟着手指改
    // —— 不清的话会拿上一次拖动的残留值做判断。
    _armDragOnDisc = _inDisc(d.localPosition);
  }

  void _onDragUpdate(DragUpdateDetails d) {
    if (_armDrag) _armDragOnDisc = _inDisc(d.localPosition);
  }

  void _onDragEnd(DragEndDetails d) {
    if (_armDrag) {
      // 唱针拨动：松手点落在盘面上 = 播放，拖离盘面 = 暂停（§12）
      if (_armDragOnDisc != widget.playing) widget.onTogglePlay();
      _armDrag = false;
      return;
    }
    if (widget.song == null) return;
    if (!_inDisc(_dragStart)) return; // 只有唱片区的横划才算切歌
    // 左划 = 下一首，右划 = 上一首（§12.1 条 2，与主流统一）
    final double vx = d.velocity.pixelsPerSecond.dx;
    if (vx.abs() < 1) return;
    if (vx < 0) {
      widget.onNext();
    } else {
      widget.onPrev();
    }
    // TODO(N11.4)：§12.1 切歌飞出/飞入动画（280ms 甩出 + 320ms 从列表行飞入）。
  }

  bool _inDisc(Offset p) => (p - _discCenter).distance <= _discR;

  void _onLongPressStart(LongPressStartDetails d) {
    if (widget.song == null) return;
    // 「与盘面重叠处唱针优先」（§12）：压在臂身包围盒上的长按不许取盘，
    // 否则想拨唱针的人会把唱片掏走。取盘只属于盘面裸露区。
    if (!_inDisc(d.localPosition) || _armZone.contains(d.localPosition)) return;
    setState(() {
      _lifted = true;
      _drag = Offset.zero;
    });
    // 「取出跟手**并暂停**」（§12）——被取出的唱片不该继续响
    if (widget.playing) widget.onTogglePlay();
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails d) {
    if (!_lifted) return;
    setState(() {
      _drag = d.localOffsetFromOrigin;
    });
  }

  Future<void> _onLongPressEnd(LongPressEndDetails d) async {
    if (!_lifted) return;
    // 松手即丢弃（§12.1 条 4）：朝最近的屏幕边缘飞出 260ms，然后进空转盘
    final Offset pos = _discCenter + _drag;
    final double dl = pos.dx;
    final double dr = 393 - pos.dx;
    final double dt = pos.dy;
    final double db = 120 - pos.dy;
    // 「1.2 倍屏宽」换算成 AnimatedSlide 的单位（子件 120 宽）
    const double kFly = 1.2 * 393 / 120;
    Offset fly;
    if (dl <= dr && dl <= dt && dl <= db) {
      fly = const Offset(-kFly, 0);
    } else if (dr <= dt && dr <= db) {
      fly = const Offset(kFly, 0);
    } else if (dt <= db) {
      fly = const Offset(0, -kFly);
    } else {
      fly = const Offset(0, kFly);
    }
    setState(() {
      _flying = true;
      _fly = fly;
    });
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (!mounted) return;
    widget.onEject();
    setState(() {
      // _flying 先落 false 再清位移：AnimatedSlide 的 duration 取当下值，
      // 这样回位是瞬时的，不会看见盘再从屏幕外「飞回来」。
      _flying = false;
      _fly = Offset.zero;
      _lifted = false;
      _drag = Offset.zero;
    });
  }

  @override
  Widget build(BuildContext context) {
    final PopTheme pt = PopThemeScope.of(context);
    final _Song? song = widget.song;
    return SizedBox(
      height: 120,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          // 腰封本体（顶边 y=60，带唱片凹弧）
          Positioned.fill(child: CustomPaint(painter: _DockBgPainter())),
          // 黑胶 / 空托盘（取盘时跟手 + 飞出）
          Positioned(
            left: _discLeft,
            top: _discTop,
            width: _discSize,
            height: _discSize,
            child: AnimatedSlide(
              duration:
                  _flying ? const Duration(milliseconds: 260) : Duration.zero,
              offset: _fly,
              child: Transform.translate(
                // 取盘上浮 8dp（§12）+ 跟手位移 —— 两者叠加，不是一个替代另一个
                offset: _lifted ? _drag + const Offset(0, -8) : Offset.zero,
                child: Transform.scale(
                  // 取盘放大 1.04（§12「长按 → 拖拽」）
                  scale: _lifted ? 1.04 : 1.0,
                  child: song == null ? _tray() : _disc(song),
                ),
              ),
            ),
          ),
          // 唱臂（姿态随 playing；首次进入轻摆）
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _wiggleCtl,
              builder: (BuildContext c, Widget? _) {
                return Transform.rotate(
                  angle: math.sin(_wiggleCtl.value * math.pi) * 0.05,
                  origin: const Offset(258, 8), // 底座轴心
                  child: CustomPaint(
                    painter:
                        _ArmPainter(playing: widget.playing && song != null),
                  ),
                );
              },
            ),
          ),
          // 左侧曲名/歌手（文字区右边界 x=120；空态换文案）
          Positioned(
            left: 20,
            bottom: 12,
            width: 100,
            child: _textBlock(song, pt),
          ),
          // 模式图标（right:12 bottom:8，44×44 热区；空态隐藏 —— §12）
          if (song != null)
            Positioned(
              right: 12,
              bottom: 8,
              width: 44,
              height: 44,
              child: ValueListenableBuilder<_PlayMode>(
                valueListenable: widget.mode,
                builder: (BuildContext c, _PlayMode m, Widget? _) {
                  return Center(child: _assetIcon(m.iconAsset, 20, pt.muted));
                },
              ),
            ),
          // 手势层（命中分派见 _onTapUp）
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTapUp: _onTapUp,
              onHorizontalDragStart: _onDragStart,
              onHorizontalDragUpdate: _onDragUpdate,
              onHorizontalDragEnd: _onDragEnd,
              onLongPressStart: _onLongPressStart,
              onLongPressMoveUpdate: _onLongPressMoveUpdate,
              onLongPressEnd: _onLongPressEnd,
            ),
          ),
        ],
      ),
    );
  }

  /// 唱片：深色渐变盘面 + 同心细纹 + 中心封面 Ø54 + 中心孔 Ø6（dock_play.html 同款）。
  Widget _disc(_Song s) {
    return DecoratedBox(
      // 1px 亮边由 painter 画；这里只补 CSS 的 0 2px 10px 投影（§8.2「1px 亮边 + 投影」）。
      // 这是**唱片自己**的贴地影，不是 §9 禁的「卡片投影」——A/B/C 对比里它是层次来源之一。
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x8C000000),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fill(child: CustomPaint(painter: _VinylDiscPainter())),
          Positioned(
            left: 33,
            top: 33,
            width: 54,
            height: 54,
            // N11.5：唱片播放时要转（十一 12-10 第 5 条）。
            // 与播放页同一套 _SpinCover（7s/圈，playing 驱动，暂停停在当前角位）；
            // 同样必须「先裁圆、再转」—— 转方块会在圆边露空。
            // 盘面沟槽是同心圆，转了也看不出来，所以只转封面这一层，省一次全盘重绘。
            child: _SpinCover(
              playing: widget.playing,
              child: ClipOval(child: _dockCover(s)),
            ),
          ),
          // 中心孔 Ø6：暗底 + 1px 亮环（无标签环，封面直接盖过盘心 —— §12.2）
          Positioned(
            left: 57,
            top: 57,
            width: 6,
            height: 6,
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xFF080808),
                shape: BoxShape.circle,
                border: Border.fromBorderSide(
                  BorderSide(color: Color(0x38EDE6DA), width: 1),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 空托盘（§12.2）：#141210→#1A1714 内凹渐变 + 1px rgba(237,230,218,0.14) 边。
  /// 亮度只比腰封高一档，避免「有盘/无盘」切换时闪一下。
  Widget _tray() {
    return CustomPaint(painter: _TrayPainter());
  }

  /// 左侧文字：文字区右边界 x=120（超出省略号）。
  /// 「右对齐到 x=120 区域」指的是**区域**右边界；B 效果图里字是左对齐排进这块的
  /// （实测「恋人」左沿 x≈21），所以这里也左对齐 + 截断。
  Widget _textBlock(_Song? s, PopTheme pt) {
    final String title = s == null ? '未选择歌曲' : s.title;
    final String sub = s == null
        ? '从列表选一首'
        : (s.artist.isEmpty ? '未知歌手' : s.artist);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: TS.base,
            fontFamily: FT.serif,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            height: 1.25,
            color: pt.text,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          sub,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: TS.xs,
            letterSpacing: 0.3,
            height: 1.2,
            color: pt.muted,
          ),
        ),
      ],
    );
  }

  /// 封面 Ø54：随包封面 → MediaStore 内嵌封面 → 生成色块兜底。
  Widget _dockCover(_Song s) {
    final String? asset = coverAssetOf(s, widget.coverIndex);
    if (asset != null) {
      return Image.asset(
        asset,
        width: 54,
        height: 54,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext c, Object e, StackTrace? st) =>
            _dockCoverFallback(s),
      );
    }
    return QueryArtworkWidget(
      id: s.id,
      type: ArtworkType.AUDIO,
      artworkFit: BoxFit.cover,
      artworkWidth: 54,
      artworkHeight: 54,
      size: 160,
      quality: 80,
      keepOldArtwork: true,
      nullArtworkWidget: _dockCoverFallback(s),
    );
  }

  Widget _dockCoverFallback(_Song s) {
    return Container(
      color: _coverColor(s),
      alignment: Alignment.center,
      child: Text(
        _firstChar(s.title),
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w500,
          color: Color(0xFFE0D6C6),
        ),
      ),
    );
  }
}

/// 腰封本体：顶边 y=60 + 唱片两侧 R18 凹弧（dock_play.html 的 dockbg 路径原样搬）。
/// 凹弧让 1px 分界线绕着唱片走，唱片看起来「嵌」进栏里 —— 这是 B 方案的识别点。
class _DockBgPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Path p = Path()
      ..moveTo(0, 60)
      ..lineTo(120.61, 60)
      ..arcToPoint(const Offset(138.12, 73.85),
          radius: const Radius.circular(18), clockwise: true)
      ..lineTo(254.88, 73.85)
      ..arcToPoint(const Offset(272.39, 60),
          radius: const Radius.circular(18), clockwise: true)
      ..lineTo(393, 60)
      ..lineTo(393, 120)
      ..lineTo(0, 120)
      ..close();
    canvas.drawPath(p, Paint()..color = const Color(0xFF141210));
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF232120),
    );
  }

  @override
  bool shouldRepaint(covariant _DockBgPainter oldDelegate) => false;
}

/// 唱片盘面：CSS 同款三段径向渐变 + 2.5px 间距同心细纹 + 1px 亮边。
/// **不额外打光**（§12.2：C 方案的高光环被否）——层次靠「更深的栏 + 1px 亮边」。
class _VinylDiscPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    const double r = 60;
    final Rect rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          colors: <Color>[
            Color(0xFF202020),
            Color(0xFF101010),
            Color(0xFF050505),
          ],
          stops: <double>[0.0, 0.62, 1.0],
        ).createShader(rect),
    );
    // 同心细纹：CSS repeating-radial-gradient 每 2.5px 一根 1px 的 3% 白线。
    // 从 r=27 起画 —— 里面会被 Ø54 封面盖住，画了也白画（省电是战略层）。
    final Paint groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x08FFFFFF);
    for (double rr = 27; rr < r - 1; rr += 2.5) {
      canvas.drawCircle(c, rr, groove);
    }
    // 1px 亮边：inset 0 0 0 1px rgba(237,230,218,0.12)
    canvas.drawCircle(
      c,
      r - 0.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x1FEDE6DA),
    );
  }

  @override
  bool shouldRepaint(covariant _VinylDiscPainter oldDelegate) => false;
}

/// N11.5：封面的「灯光层」—— 设计稿 `.coverlight` / `.coverdark` 的等价物。
///
/// 为什么单独一层、而不是画进封面图里：**灯在场景里是固定的，不跟着唱片转**。
/// 跟着转就成了「灯在转」，一眼假。
/// 左上暖光走 `BlendMode.screen`（提亮不糊色，与 CSS mix-blend-mode:screen 同义），
/// 右下压暗走正常混合（把封面边缘推回暗场，解决 236 时代那种「亮贴纸贴上去」的观感）。
class _CoverShadePainter extends CustomPainter {
  const _CoverShadePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect r = Offset.zero & size;
    // 左上暖光：中心 (6%,2%)，半径到最远角 = √(0.94²+0.98²) ≈ 1.36 个半宽
    canvas.drawRect(
      r,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = const RadialGradient(
          center: Alignment(-0.88, -0.96),
          radius: 1.36,
          colors: <Color>[
            Color(0x75FFC894), // rgba(255,200,148,0.46)
            Color(0x2EFFB078), // rgba(255,176,120,0.18)
            Color(0x00FFB078),
          ],
          stops: <double>[0, 0.26, 0.56],
        ).createShader(r),
    );
    // 右下压暗：中心 (96%,98%)，半径到最远角 ≈ 1.37 个半宽
    canvas.drawRect(
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.92, 0.96),
          radius: 1.37,
          colors: <Color>[
            Color(0x8C000000), // rgba(0,0,0,0.55)
            Color(0x2E000000), // 0.18
            Color(0x00000000),
          ],
          stops: <double>[0, 0.34, 0.64],
        ).createShader(r),
    );
  }

  @override
  bool shouldRepaint(covariant _CoverShadePainter oldDelegate) => false;
}

/// 空托盘：§12.2 的 #141210→#1A1714 内凹渐变 + 1px rgba(237,230,218,0.14)。
class _TrayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    const double r = 60;
    final Rect rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          colors: <Color>[Color(0xFF141210), Color(0xFF1A1714)],
          stops: <double>[0.0, 1.0],
        ).createShader(rect),
    );
    canvas.drawCircle(
      c,
      r - 0.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x24EDE6DA),
    );
  }

  @override
  bool shouldRepaint(covariant _TrayPainter oldDelegate) => false;
}

/// 唱臂（§12）：底座 Ø19 + 轴心 Ø3.8 + 两段折臂（暗边 3.6 / 管身 2.2 / 高光 0.9）
/// + 唱头 15×7.5 垂直于臂末段。两种姿态、形状一致：
///
///   播放态 = 针尖落盘面 0.73R、60° 方向（§12）：
///     (196.5+43.8·cos60°, 60+43.8·sin60°) = (218.4, 97.9)，折点 (235.6, 78.3)
///     —— 与 make_dock5.py 定稿三点一致（折点屏幕 y=809 即局部 78）。
///   暂停态 = 整臂绕底座**刚体旋转**到底座→针尖垂直向下（§12「保留折角、
///     不要掰直」）：旋转角 = 90° − atan2(89.9,−39.6) ≈ −23.72°，
///     三点同角旋转后折点 (265.8,81.4)、针尖 (258,106.2) —— 折角还在。
class _ArmPainter extends CustomPainter {
  const _ArmPainter({required this.playing});

  final bool playing;

  // 播放态三点（dock 局部坐标）
  static const Offset _base = Offset(258, 8);
  static const Offset _elbowPlay = Offset(235.6, 78.3);
  static const Offset _tipPlay = Offset(218.4, 97.9);
  // 暂停态 = 上面三点绕 _base 刚体旋转 −23.72° 的结果
  static const Offset _elbowPause = Offset(265.8, 81.4);
  static const Offset _tipPause = Offset(258, 106.2);

  @override
  void paint(Canvas canvas, Size size) {
    final Offset elbow = playing ? _elbowPlay : _elbowPause;
    final Offset tip = playing ? _tipPlay : _tipPause;

    // 三层同路径：暗边 → 管身 → 高光（高光整条平移 (-0.7,-0.7)，CSS 同款）
    final Path arm = Path()
      ..moveTo(_base.dx, _base.dy)
      ..lineTo(elbow.dx, elbow.dy)
      ..lineTo(tip.dx, tip.dy);
    canvas.drawPath(
      arm,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xD94A443C), // #4A443C @ .85
    );
    canvas.drawPath(
      arm,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFDCD6CC),
    );
    canvas.save();
    canvas.translate(-0.7, -0.7);
    canvas.drawPath(
      arm,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0x80FFFFFF), // 白 @ .5
    );
    canvas.restore();

    // 底座 Ø19 + 轴心 Ø3.8
    canvas.drawCircle(_base, 9.5, Paint()..color = const Color(0xF5F2ECE2));
    canvas.drawCircle(_base, 1.9, Paint()..color = const Color(0x80131110));

    // 唱头 15×7.5 白色圆角，垂直于臂末段（绕针尖转「末段角 + 90°」）
    final double seg = math.atan2(tip.dy - elbow.dy, tip.dx - elbow.dx);
    canvas.save();
    canvas.translate(tip.dx, tip.dy);
    canvas.rotate(seg + math.pi / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-7.5, -3.75, 15, 7.5),
        const Radius.circular(3.5),
      ),
      Paint()..color = const Color(0xFFF2ECE2),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ArmPainter oldDelegate) =>
      oldDelegate.playing != playing;
}
