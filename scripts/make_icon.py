#!/usr/bin/env python3
"""Generate the complete Riksdaler app icon pack.

Kept as the original entry point for existing workflows. The pack generator
lives in make_icon_pack.py so the primary icon and alternate icons stay in
sync.
"""
from make_icon_pack import main


if __name__ == "__main__":
    main()
