import os.path

app = defines["app"]
app_name = os.path.basename(app)

format = "UDZO"
filesystem = "HFS+"
files = [app]
symlinks = {"Applications": "/Applications"}
icon = defines.get("icon")

default_view = "icon-view"
window_rect = ((200, 120), (640, 400))
icon_size = 128
text_size = 13
icon_locations = {app_name: (160, 170), "Applications": (480, 170)}
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
include_icon_view_settings = True
