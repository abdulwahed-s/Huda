import os

here = defines["here"]  # noqa: F821 (dmgbuild provides `defines`)

format = "ULFO"
filesystem = "HFS+"
files = [(defines["app"], "Huda.app")]  # noqa: F821
symlinks = {"Applications": "/Applications"}
if defines.get("icon"):  # noqa: F821
    icon = defines["icon"]  # noqa: F821

background = os.path.join(here, "background.png")
window_rect = ((240, 160), (440, 612))
icon_locations = {"Huda.app": (220, 146), "Applications": (220, 420)}
icon_size = 128
text_size = 13
default_view = "icon-view"
arrange_by = None
show_status_bar = show_tab_view = show_toolbar = show_pathbar = show_sidebar = False
