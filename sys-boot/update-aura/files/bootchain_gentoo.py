#!/usr/bin/python3
# SPDX-License-Identifier: MIT
"""Gentoo layout for Aurora's shared Stage 2 updater.

Gentoo installs kernels where Debian does: installkernel writes
/boot/vmlinuz-<release>, sys-kernel/aurora-kernel installs
/usr/lib/modules/<release>/{dtb/apple/,dtb-abi}, and GRUB boots with the
device tree U-Boot hands it. grub-mkconfig sorts /boot/vmlinuz-* by version
as Debian's 10_linux does, and reads /etc/default/grub.d through the lines
aurora-boot adds to /etc/default/grub. So this is debian-aurora's
bootchain_debian.py, unchanged, with Portage's commands in its refusals.
"""
import importlib.util
import os
from pathlib import Path
import re
import sys

_spec = importlib.util.spec_from_file_location(
    'bootchain_debian',
    Path(os.environ.get('BOOTCHAIN_DEBIAN_MODULE', Path(__file__).with_name('bootchain_debian.py'))))
debian = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(debian)
Refused = debian.Refused

# bootchain_debian.py's refusal names apt and dpkg.
_APT = re.compile(r"`sudo apt remove \$\(dpkg-query -S (.+?) \| cut -d: -f1\)`")


def portage_refusal(message):
    """The refusal with Portage's command for removing the named kernel files."""
    match = _APT.search(message)
    if not match:
        return None
    return (message[:match.start()] + f'`sudo emerge --ask --unmerge $(qfile -qCv {match[1]})`' +
            message[match.end():])


class GentooUpdate(debian.DebianUpdate):
    def plan(self):
        try:
            return super().plan()
        except Refused as error:
            message = portage_refusal(str(error))
            if message is None:
                raise
            raise Refused(message) from None


def main():
    debian.DebianUpdate = GentooUpdate
    return debian.main()


if __name__ == '__main__':
    sys.exit(main())
