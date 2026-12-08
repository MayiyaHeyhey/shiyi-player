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
// ============================================================================
import 'dart:async';
import 'dart:convert';
import 'dart:ui' show FontFeature, ImageFilter; // N10 模糊背景 / N11 数字等宽

import 'package:flutter/services.dart' show rootBundle; // N11.2：读 assets 封面索引
import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier; // N11：新版 Flutter 的 material 不再导出它
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 版本号（和 pubspec 的 version 保持一致，方便截图验收时确认装的是哪一版）
String kBuild = 'v0.11.4 · N11.4';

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

  bool _playPressed = false; // N11：主播放键「按下换色」的状态（不再位移/投影）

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
      if (!mounted || idx == null || idx == _index) return;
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

  // ===== 界面 =====

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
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
                child: _body(),
              ),
              if (_index >= 0 && _index < _songs.length) _playerBar(),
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
        _diagnosticsLine(),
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
      padding: const EdgeInsets.only(bottom: 8),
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

  /// 底部播放条：曲名 + 歌手 + 进度条 + 时间 + ⏮ ⏯ ⏭
  Widget _playerBar() {
    final _Song s = _songs[_index];
    return Container(
      // N11：**通栏腰封** —— 无圆角、无描边、无投影，
      // 只用「顶部 1px 细线 + s1 面板色」与列表分开。
      // 全 App 只保留这一处面板色，它必须是唯一的主角框（N8/N9 的圆角卡片语言退场）。
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
      decoration: BoxDecoration(
        color: pt.panel,
        border: Border(top: BorderSide(color: pt.line, width: 1)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                // N10：点曲名区 → 打开全屏播放页。
                // 提示箭头用 expand_less（向上），暗示「往上展开成整页」。
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _openNowPlaying,
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              s.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              // N11：曲名回到主文字色 —— 赭石的预算只给
                              // 「正在播放的列表行」和「播放键」，播放条再抢一份就滥了。
                              style: TextStyle(
                                fontSize: TS.base,
                                fontWeight: FontWeight.w600,
                                color: pt.text,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.artist.isEmpty ? '未知歌手' : s.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: TS.xs,
                                  color: pt.muted,
                                  height: 1.2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(Icons.expand_less, size: 20, color: pt.textLow),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: _prev,
                icon: const Icon(Icons.skip_previous),
                color: pt.text,
                iconSize: 24,
                padding: EdgeInsets.zero,
                // 38 宽而不是默认 48：给新加的模式按钮腾地方，
                // 否则曲名可用宽度会从 ~203 掉到 ~153（≈8 个汉字，太挤）
                constraints:
                    const BoxConstraints.tightFor(width: 38, height: 44),
                tooltip: '上一首',
              ),
              StreamBuilder<PlayerState>(
                stream: _player.playerStateStream,
                builder:
                    (BuildContext c, AsyncSnapshot<PlayerState> snap) {
                  final bool playing = snap.data?.playing ?? false;
                  // N11：按下只换色（accent → accentDeep），不位移、不加投影 ——
                  // 「按下去沉 3dp + 投影消失」是塑料按键的语言，这一版不要。
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (_) {
                      setState(() {
                        _playPressed = true;
                      });
                    },
                    onTapUp: (_) {
                      setState(() {
                        _playPressed = false;
                      });
                    },
                    onTapCancel: () {
                      setState(() {
                        _playPressed = false;
                      });
                    },
                    onTap: () {
                      if (playing) {
                        _player.pause();
                      } else {
                        _player.play();
                      }
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _playPressed ? pt.accentDeep : pt.accent,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        playing ? Icons.pause : Icons.play_arrow,
                        size: 24,
                        color: pt.ink, // 图标「挖空」成底色 —— 印刷感，不是系统感
                      ),
                    ),
                  );
                },
              ),
              IconButton(
                onPressed: _next,
                icon: const Icon(Icons.skip_next),
                color: pt.text,
                iconSize: 24,
                padding: EdgeInsets.zero,
                constraints:
                    const BoxConstraints.tightFor(width: 38, height: 44),
                tooltip: '下一首',
              ),
              // N11 追加（十一 16:42「加」）：模式档位也要在播放条上可见、可切。
              //
              // 为什么放最右、只给图标不给文字：
              //   · 放最右 = 紧挨传输控件，拇指区，不打断「曲名 → 播放键」这条主线
              //   · 只给图标 = 播放条横向本来就紧，文字会把曲名挤掉 60px
              //   · 图标本身能表意（↻ / ⇄ / ↻¹），点一下还有 toast 报档位名
              // 为什么必须用 ValueListenableBuilder：档位存在 _mode 里，
              //   这里不订阅就只会在整页重建时更新（而播放条平时不重建）。
              ValueListenableBuilder<_PlayMode>(
                valueListenable: _mode,
                builder: (BuildContext c, _PlayMode m, Widget? _) {
                  final bool custom = m != _PlayMode.sequence;
                  return IconButton(
                    onPressed: () {
                      // 先切（同步生效），再报档位名 —— 32px 的图标变化太细，
                      // 不报一句，点完会怀疑自己点没点上。
                      _cyclePlayMode();
                      _toast(m.next.label);
                    },
                    icon: Icon(m.icon, size: 20),
                    color: custom ? pt.accent : pt.textLow,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints.tightFor(width: 34, height: 44),
                    tooltip: m.label,
                  );
                },
              ),
            ],
          ),
          _progressRow(),
        ],
      ),
    );
  }

  Widget _progressRow() {
    return StreamBuilder<Duration?>(
      stream: _player.durationStream,
      builder: (BuildContext c1, AsyncSnapshot<Duration?> ds) {
        final int totalMs = ds.data?.inMilliseconds ?? 0;
        return StreamBuilder<Duration>(
          stream: _player.positionStream,
          builder: (BuildContext c2, AsyncSnapshot<Duration> ps) {
            final int posMs = _dragMs?.round() ?? (ps.data?.inMilliseconds ?? 0);
            final double maxMs = totalMs > 0 ? totalMs.toDouble() : 1.0;
            final double val =
                posMs.clamp(0, maxMs.toInt()).toDouble();
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    // N11：轨道 4→3dp、拇指 7→6dp —— 进度是信息，不是装饰。
                    // 细轨 + 小拇指读起来像一条印刷的刻度线。
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 6, elevation: 0),
                    overlayShape:
                        const RoundSliderOverlayShape(overlayRadius: 12),
                  ),
                  child: Slider(
                    value: val,
                    max: maxMs,
                    activeColor: pt.accent,
                    inactiveColor: pt.inset,
                    onChanged: totalMs > 0
                        ? (double v) {
                            setState(() {
                              _dragMs = v;
                            });
                          }
                        : null,
                    onChangeEnd: totalMs > 0
                        ? (double v) {
                            _player.seek(Duration(milliseconds: v.round()));
                            setState(() {
                              _dragMs = null;
                            });
                          }
                        : null,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    children: <Widget>[
                      Text(
                        _mmss(posMs),
                        // N11：不用 SpaceGrotesk（只有 700 粗，比 w600 曲名还重），
                        // 改系统字 + tabular 等宽 —— 时间走动时数字不抖。
                        style: TextStyle(
                            fontSize: TS.xs,
                            color: pt.muted,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures()
                            ]),
                      ),
                      const Spacer(),
                      Text(
                        _mmss(totalMs),
                        style: TextStyle(
                            fontSize: TS.xs,
                            color: pt.muted,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures()
                            ]),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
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
//  N10：正在播放（全屏页）
//
//  构图蓝本 = 十一给的参考图 4：深底 + 方形封面卡 + 唱片右侧半露 + 控件在下。
//  背景 = 参考图 1 的做法（封面放大模糊 + 暗遮罩）—— **零新依赖**。
//  不做「取色渐变」：老歌封面取色容易脏，而模糊原封面永远不会脏，它就是封面本身。
//
//  🔴 状态一律用 StreamBuilder 读播放器（currentIndex / position / playerState /
//     shuffleModeEnabled）—— 这样无论切歌来自页面内按钮、后台自动切、还是通知栏，
//     页面都跟着变，不会出现「显示 A 却在播 B」这种最难查的错位。
//
//  🔴 唱片**不转**（十一拍板 1B + 战略层省电）：静态 CustomPaint 画同心圆，
//     零动画零重绘；要照片级质感才需要换图片，但那会加体积且不能随主题变色。
// ============================================================================
class _NowPlayingPage extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final PopTheme pt = PopThemeScope.of(context);
    return Scaffold(
      backgroundColor: pt.ink,
      body: StreamBuilder<int?>(
        stream: player.currentIndexStream,
        builder: (BuildContext c, AsyncSnapshot<int?> snap) {
          final int i = snap.data ?? player.currentIndex ?? 0;
          if (songs.isEmpty || i < 0 || i >= songs.length) {
            return const SizedBox.shrink();
          }
          final _Song s = songs[i];
          return Stack(
            children: <Widget>[
              Positioned.fill(child: _backdrop(s, pt)),
              SafeArea(child: _content(context, s, pt)),
            ],
          );
        },
      ),
    );
  }

  /// 模糊氛围背景：封面放大 → 高斯模糊 → 压一层暗色。
  /// 只在切歌时重算一次（静态），不是每帧 —— 不违背省电目标。
  ///
  /// N11：遮罩从 0.76 提到 **0.84** —— 0.76 会把封面糊成一层灰雾，
  /// 既不够暗（字要用力才读得清）也不够亮（等于白糊）。压到 0.84 之后
  /// 只剩「这首歌的余韵」一层极淡的色偏，正文对比度才真正站得住。
  /// 没封面时不再模糊一块纯色（那纯属浪费解码），直接给页底色。
  Widget _backdrop(_Song s, PopTheme pt) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
          child: Transform.scale(
            scale: 1.4,
            child: coverAssetOf(s, coverIndex) != null
                ? Image.asset(coverAssetOf(s, coverIndex)!,
                    fit: BoxFit.cover,
                    errorBuilder: (BuildContext c, Object e, StackTrace? st) =>
                        Container(color: pt.ink))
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
    );
  }

  Widget _content(BuildContext context, _Song s, PopTheme pt) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
          child: Row(
            children: <Widget>[
              IconButton(
                icon: Icon(Icons.expand_more, color: pt.text),
                tooltip: '回到曲库',
                onPressed: () => Navigator.pop(context),
              ),
              Expanded(
                child: Text(
                  '正在播放',
                  textAlign: TextAlign.center,
                  // N11：字距 1.5→3.2。四个字的标签，字距一松就变成「印上去的」。
                  style: TextStyle(
                      fontSize: TS.xs, color: pt.muted, letterSpacing: 3.2),
                ),
              ),
              IconButton(
                icon: Icon(Icons.timer_outlined, color: pt.muted),
                tooltip: '睡眠定时',
                onPressed: () => _sleepSheet(context, pt),
              ),
            ],
          ),
        ),
        Expanded(
          child: Center(child: _artBlock(s, pt)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // N11：曲名 22→40。这是全 App 唯一的 40 级字号 ——
              // 播放页是「内页」，曲名就是标题。
              Text(
                s.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: TS.xl,
                    fontWeight: FontWeight.w700,
                    color: pt.text,
                    letterSpacing: 0.6,
                    height: 1.25),
              ),
              const SizedBox(height: 9),
              Text(
                s.artist.isEmpty ? '未知歌手' : s.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: TS.xs, color: pt.muted, letterSpacing: 0.3),
              ),
              const SizedBox(height: 14),
              _starsInline(s, pt),
            ],
          ),
        ),
        const SizedBox(height: 26),
        _progress(s, pt),
        const SizedBox(height: 2),
        // 顺序 / 随机 —— 十一拍板：入口跟着播放组件走
        _modeButton(pt),
        const SizedBox(height: 4),
        _controls(pt),
        const SizedBox(height: 18),
      ],
    );
  }

  /// N11：唱片内页的「图版」—— 232px 方形色块。
  ///
  /// 走查修正①：播放页原本最大的元素是「没有信息的色块」（75% 的歌没封面），
  /// 等于把最大的版面给了不承载信息的元素。现在曲目编号印在色块里，
  /// 它变成一张有编号的图版，而不是一块色板（见 `_fallbackBig`）。
  ///
  /// 尺寸从「屏宽 - 96」改成**固定 232**：屏幕越宽方块越大，到了平板上
  /// 会变成一个巨大的空色块；固定尺寸才像一张印好的图版。
  Widget _artBlock(_Song s, PopTheme pt) {
    const double size = 232;
    final String? asset = coverAssetOf(s, coverIndex);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: asset != null
                  ? Image.asset(asset,
                      width: size,
                      height: size,
                      fit: BoxFit.cover,
                      errorBuilder:
                          (BuildContext c, Object e, StackTrace? st) =>
                              _fallbackBig(s, pt))
                  : QueryArtworkWidget(
                id: s.id,
                type: ArtworkType.AUDIO,
                artworkFit: BoxFit.cover,
                artworkWidth: size,
                artworkHeight: size,
                artworkBorder: BorderRadius.circular(4),
                size: 600,
                quality: 90,
                keepOldArtwork: true,
                nullArtworkWidget: _fallbackBig(s, pt),
              ),
            ),
          ),
          // N11：黑胶唱片默认不显示（见 kShowVinyl 的说明）。
          if (kShowVinyl)
            Positioned(
              right: -size * 0.30,
              top: size * 0.19,
              child: CustomPaint(
                size: Size(size * 0.62, size * 0.62),
                painter: _VinylPainter(pt: pt),
              ),
            ),
        ],
      ),
    );
  }

  /// 没有内嵌封面时的「图版」：暖色域生成色 + 大首字 + 曲目编号。
  ///
  /// 编号用 fileName hash 取四位 —— **固定不变**（内页编号是收藏编号，
  /// 不能随排序或重新扫描而漂移，所以不用 MediaStore id，也不列表下标）。
  Widget _fallbackBig(_Song s, PopTheme pt) {
    final int h = _hash(s.fileName.isEmpty ? s.title : s.fileName);
    final String no = (h % 10000).toString().padLeft(4, '0');
    return Container(
      color: _coverColor(s),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Center(
            child: Text(
              _firstChar(s.title),
              style: const TextStyle(
                fontSize: 70,
                fontWeight: FontWeight.w500,
                color: Color(0xFFE0D6C6),
              ),
            ),
          ),
          Positioned(
            left: 14,
            bottom: 13,
            child: Text(
              'NO. $no / ${songs.length}',
              style: TextStyle(
                fontSize: TS.xs,
                letterSpacing: 2.4,
                color: const Color(0xFFE0D6C6),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// N11.4：星星行。
  ///
  /// 两处修正：
  /// 1) 外面套 `ValueListenableBuilder` —— 评分发生在曲库页，本页必须被通知重绘；
  /// 2) 点击热区从 22×22 放大到 30×30（原来太小，手指经常点空，
  ///    点空和「没反应」在体感上是一回事）。
  Widget _starsInline(_Song s, PopTheme pt) {
    return ValueListenableBuilder<int>(
      valueListenable: starsRev,
      builder: (BuildContext c, int _, Widget? __) {
        final int cur = stars[s.fileName] ?? 0;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List<Widget>.generate(5, (int k) {
            return IconButton(
              padding: EdgeInsets.zero,
              constraints:
                  const BoxConstraints.tightFor(width: 30, height: 30),
              iconSize: 22,
              icon: Icon(
                k < cur ? Icons.star : Icons.star_border,
                color: k < cur ? pt.accent : pt.starOff,
              ),
              onPressed: () => onRate(s, k + 1),
            );
          }),
        );
      },
    );
  }

  Widget _progress(_Song s, PopTheme pt) {
    return StreamBuilder<Duration>(
      stream: player.positionStream,
      builder: (BuildContext c, AsyncSnapshot<Duration> snap) {
        final int cur = (snap.data ?? Duration.zero).inMilliseconds;
        final int total = s.durMs > 0 ? s.durMs : 1;
        double v = cur / total;
        if (v < 0) v = 0;
        if (v > 1) v = 1;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: <Widget>[
              SliderTheme(
                data: SliderThemeData(
                  // N11：3dp 细轨 + 6dp 拇指 + 主文字色的拇指 —— 像一条刻度线。
                  trackHeight: 3,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 6),
                  activeTrackColor: pt.accent,
                  inactiveTrackColor: pt.line,
                  thumbColor: pt.text,
                ),
                child: Slider(
                  value: v,
                  onChanged: (double x) {
                    player.seek(Duration(milliseconds: (x * total).round()));
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    _mmss(cur),
                    style: TextStyle(
                        fontSize: TS.xs,
                        color: pt.muted,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures()
                        ]),
                  ),
                  Text(
                    _mmss(total),
                    style: TextStyle(
                        fontSize: TS.xs,
                        color: pt.muted,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures()
                        ]),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// 播放模式按钮：点一下换一档（顺序 → 随机 → 单曲 → 顺序）。
  ///
  /// N11 追加：原来只有「顺序 / 随机」两档，现在是三档。
  /// 为什么不做成弹出菜单让人选：这个按钮一天点不了几次，但**每次点都是
  /// 「换个听法」而不是「做一次配置」** —— 循环着点比开面板快，
  /// 而且当前档位一直写在按钮上，不用记。
  Widget _modeButton(PopTheme pt) {
    return ValueListenableBuilder<_PlayMode>(
      valueListenable: mode,
      builder: (BuildContext c, _PlayMode m, Widget? _) {
        final bool custom = m != _PlayMode.sequence;
        return TextButton.icon(
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 34),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: Icon(
            m.icon,
            size: 17,
            // 赭石只点在图标上：非默认档位才亮，默认档位保持安静
            color: custom ? pt.accent : pt.muted,
          ),
          label: Text(
            m.label,
            style: TextStyle(
                fontSize: TS.xs,
                letterSpacing: 1.4,
                color: custom ? pt.text : pt.muted),
          ),
          onPressed: onCycleMode,
        );
      },
    );
  }

  /// 控件区：⏮ / 大播放键 68px / ⏭ —— 位于屏幕下半部（拇指区）。
  /// N11：去掉描边与硬投影，只留一个赭石实心圆 —— 全页唯一的「实物」。
  Widget _controls(PopTheme pt) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        IconButton(
          iconSize: 32,
          icon: Icon(Icons.skip_previous, color: pt.text),
          tooltip: '上一首',
          onPressed: onPrev,
        ),
        const SizedBox(width: 36),
        StreamBuilder<PlayerState>(
          stream: player.playerStateStream,
          builder: (BuildContext c, AsyncSnapshot<PlayerState> snap) {
            final bool playing = snap.data?.playing ?? false;
            return GestureDetector(
              onTap: () {
                if (playing) {
                  player.pause();
                } else {
                  player.play();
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
                  color: pt.ink,
                ),
              ),
            );
          },
        ),
        const SizedBox(width: 36),
        IconButton(
          iconSize: 32,
          icon: Icon(Icons.skip_next, color: pt.text),
          tooltip: '下一首',
          onPressed: onNext,
        ),
      ],
    );
  }

  void _sleepSheet(BuildContext context, PopTheme pt) {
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
                child: Text('多久以后停止播放',
                    style: TextStyle(fontSize: TS.xs, color: pt.muted)),
              ),
              for (final int m in const <int>[15, 30, 60])
                ListTile(
                  title: Text('$m 分钟后',
                      style: TextStyle(fontSize: TS.base, color: pt.text)),
                  onTap: () {
                    Navigator.pop(c);
                    onSleep(m);
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 静态黑胶唱片（同心圆沟槽 + 琥珀标签 + 中心孔）。
/// **不转** —— 零动画零重绘，符合战略层「省电」。
class _VinylPainter extends CustomPainter {
  const _VinylPainter({required this.pt});

  final PopTheme pt;

  @override
  void paint(Canvas canvas, Size size) {
    final double r = size.width / 2;
    final Offset c = Offset(r, r);

    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF1A1512));
    final Paint groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = pt.line.withOpacity(0.55);
    for (double rr = r * 0.40; rr < r * 0.95; rr += 4) {
      canvas.drawCircle(c, rr, groove);
    }
    canvas.drawCircle(c, r * 0.34, Paint()..color = pt.accent);
    canvas.drawCircle(c, r * 0.05, Paint()..color = pt.ink);
  }

  @override
  bool shouldRepaint(covariant _VinylPainter old) => old.pt != pt;
}
