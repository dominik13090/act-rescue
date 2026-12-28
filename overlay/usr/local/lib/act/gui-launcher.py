#!/usr/bin/env python3
"""Teljes kepernyos alkalmazas-indito. Ctrl+Esc: vissza az ACT shellbe (openbox kezeli)."""
import shutil
import subprocess
import tkinter as tk

APPS = [
    ("Partíciók", "GParted", ["gparted"]),
    ("Lemezek", "GNOME Disks", ["gnome-disks"]),
    ("S.M.A.R.T.", "GSmartControl", ["gsmartcontrol"]),
    ("Fájlok", "másolás, mentés", ["pcmanfm"]),
    ("Böngésző", "Firefox ESR", ["firefox-esr"]),
    ("Szerkesztő", "Mousepad", ["mousepad"]),
    ("Terminál", "ACT shell", ["xterm", "-fa", "DejaVu Sans Mono", "-fs", "12", "-e", "bash"]),
    ("Helyfoglalás", "Baobab", ["baobab"]),
    ("Hex", "GHex", ["ghex"]),
    ("Képek", "mentett fotók", ["ristretto"]),
    ("PDF", "Evince", ["evince"]),
    ("Hálózat", "Wireshark", ["wireshark"]),
]

BG, CARD, FG, ACCENT = "#101820", "#1c2b36", "#e8f1f2", "#2ec4b6"


def main():
    root = tk.Tk()
    root.title("ACT")
    root.configure(bg=BG)
    root.attributes("-fullscreen", True)

    tk.Label(root, text="ACT — Advanced Computer Tool", bg=BG, fg=ACCENT,
             font=("DejaVu Sans", 26, "bold")).pack(pady=(40, 6))
    tk.Label(root, text="Ctrl+Esc: vissza a shellbe", bg=BG, fg=FG,
             font=("DejaVu Sans", 13)).pack(pady=(0, 24))
    grid = tk.Frame(root, bg=BG)
    grid.pack()

    def start(cmd):
        try:
            subprocess.Popen(cmd)
        except OSError as exc:
            print(f"Nem indithato {cmd[0]}: {exc}")

    available = [a for a in APPS if shutil.which(a[2][0])]
    for i, (name, hint, cmd) in enumerate(available):
        tk.Button(grid, text=f"{name}\n{hint}", width=18, height=4, bg=CARD, fg=FG,
                  activebackground=ACCENT, relief="flat", font=("DejaVu Sans", 13),
                  command=lambda c=cmd: start(c)).grid(row=i // 4, column=i % 4, padx=8, pady=8)
    if not available:
        tk.Label(grid, text="Nincs telepített grafikus alkalmazás.", bg=BG, fg=FG).pack()
    root.mainloop()


if __name__ == "__main__":
    main()
