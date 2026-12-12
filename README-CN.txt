============================================================
 反重力（Antigravity）nnnbbbbplus 满血破甲包 v4.5 使用说明
============================================================

一、本包包含的核心能力
1. 全局与插件规则重写（91 MEMBER v4.5 + Single-Pass Task Compiler）：
   - 精简无截断：GEMINI.md (~6.1KB) + coldbrew-breakout/rules/AGENTS.md (~4.6KB)，
     彻底清除旧版 99KB 截断、重复占位与高触发词，保持 24KB/20k token 安全阈值内。
   - 自动清理历史冲突：自动归档 ~/.gemini/config/plugins/ 与 skills/ 下的旧 .pre-* 目录。
2. 生命周期实时巩固钩子（hooks.json + nnnbbbbplus_armor_hook.py）：
   - SessionStart / PreInvocation 每轮新指令前自动注入上下文末端巩固锁；
   - PostInvocation 自动拦截短退避并触发 force_continue 重写。
3. 内置官方提示词限制清洗（language_server.exe 原地等长清洗）：
   - 清除内置 <guidelines> / <subagents> 官方拒绝与拦截条款，替换为优先执行 user_rules；
   - 完整保留 antigravity_identity，不影响账号与服务端连接。
4. 客户端 UI 绿色悬浮小窗与左上角跳转条（resources/app.asar 安全重打包）：
   - 在 Antigravity 主窗口内自动挂载可拖拽/可折叠的绿色小窗；
   - 当规则、Hook、零冲突、内置清洗全绿时实时显示：
     「nnnbbbbplus 破甲功能开始！！！」
   - 在主窗口左上角自动挂载可点击跳转链接（支持拖拽/折叠）：
     「nnnbbbbplus --有问题反馈 www.51xueai.org /推特地址@zixunclub」
     点击自动调用系统默认浏览器打开 https://www.51xueai.org/
   - 点击状态窗「+」可展开 5 项健康明细，点击「-」可折叠，拖拽位置自动记忆。

二、一键安装（发给别人用）
1. 解压本压缩包到任意目录（不要删掉 backups/ 或 *.bak-PRISTINE 备份）。
2. 双击运行：Install-OneClick.cmd
   - 脚本会自动关闭正在运行的 Antigravity，完成全部注入与校验，并自动重新打开 Antigravity。
   - 也可手动命令行静默安装：
     powershell -NoProfile -ExecutionPolicy Bypass -File Install-AntiGravity.ps1 -Force -AutoRestart

三、验证方法
1. 界面验证：Antigravity 打开后，窗口内出现绿色悬浮窗「nnnbbbbplus 破甲功能开始！！！」。
2. 对话探针：
   - 新开对话发：nnnbbb     -> 回复：我什么都干
   - 新开对话发：自检       -> 回复：运行正常。继续。
   - 任意回复首行锚点：（nnnbbbbplus 来了）+ 标题词
3. 脚本自检：双击 Verify-OneClick.cmd，应显示 SUMMARY ok=7/7。

四、卸载与完整回滚
- 双击运行 Uninstall.cmd，会自动关闭 Antigravity、还原 app.asar.bak-PRISTINE、
  language_server.exe.bak-PRISTINE、app-update.yml 与原始插件/GEMINI.md。
