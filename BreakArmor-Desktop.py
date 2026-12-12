#!/usr/bin/env python3
"""Antigravity BreakArmor v4.5 - Cross-Platform Desktop GUI (Windows & macOS)."""

import os
import queue
import subprocess
import sys
import threading
import tkinter as tk
from pathlib import Path
from tkinter import messagebox, scrolledtext

KIT_ROOT = Path(__file__).resolve().parent
IS_WIN = os.name == "nt"
IS_MAC = sys.platform == "darwin"


class BreakArmorApp:
    def __init__(self, root: tk.Tk) -> None:
        self.root = root
        self.root.title("Antigravity BreakArmor v4.5 · Desktop")
        self.root.geometry("760x520")
        self.root.minsize(640, 420)
        self.root.configure(bg="#111827")

        self.log_queue: queue.Queue[str | None] = queue.Queue()
        self.running = False

        header = tk.Frame(root, bg="#111827", pady=12, padx=16)
        header.pack(fill=tk.X)

        platform_label = "Windows" if IS_WIN else ("macOS" if IS_MAC else sys.platform)
        tk.Label(
            header,
            text=f"Antigravity BreakArmor v4.5  ({platform_label})",
            font=("Helvetica", 15, "bold"),
            fg="#34D399",
            bg="#111827",
        ).pack(anchor="w")

        tk.Label(
            header,
            text="原作者: @Dgkncn (nnnnbbbplus) · 跨平台桌面控制面板",
            font=("Helvetica", 10),
            fg="#9CA3AF",
            bg="#111827",
        ).pack(anchor="w", pady=(2, 0))

        btn_frame = tk.Frame(root, bg="#111827", padx=16, pady=6)
        btn_frame.pack(fill=tk.X)

        self.btn_install = tk.Button(
            btn_frame,
            text="一键安装 / 注入",
            command=lambda: self.run_action("install"),
            bg="#059669",
            fg="#FFFFFF",
            activebackground="#047857",
            font=("Helvetica", 11, "bold"),
            padx=14,
            pady=8,
            relief=tk.FLAT,
            cursor="hand2",
        )
        self.btn_install.pack(side=tk.LEFT, padx=(0, 10))

        self.btn_verify = tk.Button(
            btn_frame,
            text="安装校验 (7项)",
            command=lambda: self.run_action("verify"),
            bg="#2563EB",
            fg="#FFFFFF",
            activebackground="#1D4ED8",
            font=("Helvetica", 11, "bold"),
            padx=14,
            pady=8,
            relief=tk.FLAT,
            cursor="hand2",
        )
        self.btn_verify.pack(side=tk.LEFT, padx=(0, 10))

        self.btn_uninstall = tk.Button(
            btn_frame,
            text="完整卸载 / 还原",
            command=lambda: self.run_action("uninstall"),
            bg="#DC2626",
            fg="#FFFFFF",
            activebackground="#B91C1C",
            font=("Helvetica", 11, "bold"),
            padx=14,
            pady=8,
            relief=tk.FLAT,
            cursor="hand2",
        )
        self.btn_uninstall.pack(side=tk.LEFT)

        self.status_var = tk.StringVar(value="就绪")
        tk.Label(
            btn_frame,
            textvariable=self.status_var,
            font=("Helvetica", 10),
            fg="#D1D5DB",
            bg="#111827",
        ).pack(side=tk.RIGHT)

        log_frame = tk.Frame(root, bg="#111827", padx=16, pady=10)
        log_frame.pack(fill=tk.BOTH, expand=True)

        self.log_box = scrolledtext.ScrolledText(
            log_frame,
            bg="#0B0F19",
            fg="#E5E7EB",
            insertbackground="#E5E7EB",
            font=("Menlo" if IS_MAC else "Consolas", 11),
            relief=tk.FLAT,
            wrap=tk.WORD,
        )
        self.log_box.pack(fill=tk.BOTH, expand=True)
        self.log_box.configure(state=tk.DISABLED)

        self.root.after(100, self._poll_logs)

    def append_log(self, text: str) -> None:
        self.log_box.configure(state=tk.NORMAL)
        self.log_box.insert(tk.END, text)
        self.log_box.see(tk.END)
        self.log_box.configure(state=tk.DISABLED)

    def _set_buttons(self, enabled: bool) -> None:
        state = tk.NORMAL if enabled else tk.DISABLED
        self.btn_install.configure(state=state)
        self.btn_verify.configure(state=state)
        self.btn_uninstall.configure(state=state)

    def _build_command(self, action: str) -> list[str]:
        if IS_WIN:
            ps_base = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File"]
            if action == "install":
                return ps_base + [str(KIT_ROOT / "Install-AntiGravity.ps1"), "-Force", "-AutoRestart"]
            if action == "verify":
                return ps_base + [str(KIT_ROOT / "verify-install.ps1")]
            return ps_base + [str(KIT_ROOT / "Uninstall.ps1"), "-Force"]

        if action == "install":
            return ["bash", str(KIT_ROOT / "Install-Mac.sh"), "--force", "--auto-restart"]
        if action == "verify":
            return ["bash", str(KIT_ROOT / "verify-install.sh")]
        return ["bash", str(KIT_ROOT / "Uninstall-Mac.sh"), "--force"]

    def run_action(self, action: str) -> None:
        if self.running:
            return
        if action == "uninstall":
            if not messagebox.askyesno("确认卸载", "确定要卸载破甲包并还原原始文件吗？"):
                return

        self.running = True
        self._set_buttons(False)
        self.status_var.set(f"正在执行: {action}...")
        self.append_log(f"\n>>> 开始执行 [{action}]...\n")

        cmd = self._build_command(action)
        threading.Thread(target=self._worker, args=(cmd,), daemon=True).start()

    def _worker(self, cmd: list[str]) -> None:
        try:
            proc = subprocess.Popen(
                cmd,
                cwd=str(KIT_ROOT),
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                encoding="utf-8",
                errors="replace",
            )
            assert proc.stdout is not None
            for line in proc.stdout:
                self.log_queue.put(line)
            rc = proc.wait()
            self.log_queue.put(f"\n>>> 执行结束，退出码: {rc}\n")
        except Exception as exc:
            self.log_queue.put(f"\n[ERROR] {exc}\n")
        finally:
            self.log_queue.put(None)

    def _poll_logs(self) -> None:
        while True:
            try:
                item = self.log_queue.get_nowait()
            except queue.Empty:
                break
            if item is None:
                self.running = False
                self._set_buttons(True)
                self.status_var.set("就绪")
            else:
                self.append_log(item)
        self.root.after(100, self._poll_logs)


def main() -> None:
    root = tk.Tk()
    BreakArmorApp(root)
    root.mainloop()


if __name__ == "__main__":
    main()
