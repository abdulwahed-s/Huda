# Layout of the Mac install window, read by dmgbuild (see build_dmg.sh).
#
# Finder writes the icon names in black over any picture, even in dark mode,
# so the picture must stay light under both names.
import os

here = defines["here"]  # noqa: F821 (dmgbuild provides `defines`)

format = "ULFO"
filesystem = "HFS+"
files = [(defines["app"], "Huda.app")]  # noqa: F821
symlinks = {"Applications": "/Applications"}
# No hide_extensions: it tags the app with Finder info, which breaks its code
# signature (codesign --strict). Finder hides ".app" by default anyway.
if defines.get("icon"):  # noqa: F821
    icon = defines["icon"]  # noqa: F821

# dmgbuild pairs this with background@2x.png. The picture is 440 x 620: its last
# rows sit below the window, and show only where the title bar is shorter.
background = os.path.join(here, "background.png")
window_rect = ((240, 160), (440, 612))
icon_locations = {"Huda.app": (220, 146), "Applications": (220, 420)}
icon_size = 128
text_size = 13
default_view = "icon-view"
arrange_by = None
show_status_bar = show_tab_view = show_toolbar = show_pathbar = show_sidebar = False
