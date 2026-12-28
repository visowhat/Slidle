# 滑滑乐 Slidle

竖屏休闲滑动消除游戏，首发范围为简体中文 Web 版。Android、iOS、微信小程序和抖音小程序暂不在本阶段导出。

## 当前玩法

- 前 10 关为 6 x 6，中段扩展为 8 x 8，后 10 关扩展为 10 x 10。
- 第 1 关起同时出现万、筒、条三门数牌，每门先开放 1–5；第 4、6、8、10 关依次开放到 6、7、8、9。第 11 关加入字牌。首页小棋盘跟随已解锁关卡。8 张花牌仅保留图案，不参与当前 30 关。
- 星砖用金底九万和星标倍率表示；有星砖的关卡不另发普通九万。配对只看相同牌面，不需要按麻将规则组牌。
- 轻点砖块，配对同排或同列、路径无遮挡的相同砖块。砖块中间可以有空格，不必贴邻；点击来源有多个目标时，再点亮起的目标。
- 按住并直线滑动时，手指前方连续相接的砖块一起平移，可停在任意格。松手后仅主动砖与同排或同列目标配上时消除；在成功配对时被推走但未参与的砖块留在新位置，未配对则整组回弹。越过空格的配对会吸附至目标旁再消除。
- 普通配对不触发自动扫盘。短时间内连续手动操作形成连消；高倍时限更短。
- 第 2 关的 4 块星砖固定在中央四格，方便演示。第 7、12、17、22、27 关每次开局随机摆放 4 块星砖。
- 星砖角标显示当前蓄能层数。开局、断连或只有 1 次连消时为 ×1；从 2 连消起，层数等于当前连消数。普通砖和星砖每次手动配对都增加 1 次连消。
- 星砖配对时，按确认配对前显示的层数，每层额外消除 1 对普通砖，剩余不足时只消除现有的对数。额外消除无视遮挡，跳过所有特殊砖，不增加连消和回合数。
- 配对或额外清除的位置原地留空，不下落、不补砖。10 分钟倒计时，清空过关；提示、撤销和洗牌均可用。
- 关卡解锁和星级存于本机；不要求联网，也没有账号或后端依赖。

录屏为 30 fps。首局第 14.37–15.37 秒展示三砖联动上移，主动砖消除，另外两砖停在新位置；第 29.57–30.80 秒展示横向拖动后纵向吸附。第二局第 51–54 秒是特殊砖额外清除，滑滑乐使用原创星砖表现。特殊砖的选取目标顺序、拖动松手阈值和高倍连消下限为本项目设定。录屏及其复盘测试均不打入 Web 包。

## 特殊砖

每隔 4 关首次介绍一种特殊砖。数量配置见 [special_tiles.gd](scripts/special_tiles.gd)，后续难度和引导见 [玩法记录](specs/slidle/gdd.md)。

| 首次 | 类型 | 规则 |
| --- | --- | --- |
| 2 | 充能星星砖 | 以确认前的角标结算额外消除。 |
| 6 | 冰冻砖 | 可以直接配对，不能主动移动或被推。每次邻消融一层；第 23 关起部分砖有双层冰，单层不标数字。 |
| 10 | 隐藏砖 | 问号挡住牌面，不能被配对或主动移动，可被推动。邻消后恢复原图。 |
| 14 | 随机砖 | 每局 3～7 块，可移动、推拉和配对。每 3 次成功的手动配对，仍在场的随机砖原地交换图案。消除的图案退出，最后 1 块不再交换。 |

邻消以移动后的落点和所有被清除的格子为准，只算上下左右，包含星砖奖励清除。同一回合相邻多次只处理一次。洗牌保持冰砖和空格原位，其余标记随砖移动；撤销恢复牌面、标记、连消、换面倒数和后续随机顺序。

首次遇到某种砖时暂停计时并演示。确认后记入本机存档，选关右上角的问号只列出进度已解锁的砖种，点整行可回看。

## 本地开发

使用 Godot 4.7.2 打开 `project.godot`。运行项目即可进入首页。

前 3 项检查 30 关按提示不洗牌通关、录屏首局的 18 次消除和 7 次回弹、三种尺寸的输入与撤销。后 3 项检查特殊砖规则、动画手势及教学存档：

```powershell
$godot = 'D:\Program Files\Godot\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --script res://scripts/test_board.gd
& $godot --headless --path . --script res://tests/recording_replay.gd
& $godot --headless --path . --script res://tests/gesture_replay.gd
& $godot --headless --path . --script res://tests/special_tiles.gd
& $godot --headless --path . --script res://tests/special_gestures.gd
& $godot --headless --path . --script res://tests/special_guide_replay.gd
```

Web 字体子集可用 `python -X utf8 tools/subset_font.py` 检查，覆盖界面文案、常用简体字和标点。

导出单线程 Web 版：

```powershell
New-Item -ItemType Directory -Force dist | Out-Null
& 'D:\Program Files\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --export-release Web res://dist/index.html
node tools/compress_web.cjs
```

## Web 发布

静态站点 URL 为 `https://witfun.cn/Slidle/`，对应服务器目录 `C:\Server\Site\Slidle\`。导出产物为 `dist/` 下的 HTML、Godot JavaScript/WebAssembly 和资源包。Web 预设关闭线程支持，避免新增跨源隔离响应头，适合与现有站点共存。

Nginx 仅有 `/Slidle/` 独立 location，并启用 `gzip_static`；配置片段见 `deploy/slidle-location.conf`。`.gz` sidecar 会把 WebAssembly 传输体积从约 39.5 MB 降到约 10 MB；未声明 gzip 的请求仍可读取原文件。该 location 不改变其它站点路径。

本机 Web 预览使用 `http://127.0.0.1:8766/`。线上发布后仍应在目标安卓、iOS 浏览器和各小程序容器内单独验收；这些平台包和弱联机服务端不包含在本阶段。

## 素材

麻将牌面和界面图标均为本项目原创绘制。`assets/mahjong.svg` 为 9 列、5 行的矢量图集，依次存放万、字、筒、条、花共 42 张牌面。牌种开放关卡在 `scripts/mahjong.gd` 的 `FIRST_LEVEL` 中配置。简体中文 UI 字体基于 Noto Sans CJK SC 子集化并改名为 Slidle UI，遵循 SIL Open Font License 1.1；随项目附带 `assets/fonts/OFL-1.1.txt`。
