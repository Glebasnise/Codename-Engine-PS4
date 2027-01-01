#!/bin/bash
# Codename Engine 1.0.1 -> C++ (into ./cne-out). Run from a folder holding haxe, hxcpp, lime.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
get() { [ -d $1 ] && return; git init -q $1; git -C $1 fetch -q --depth 1 https://github.com/$2 $3; git -C $1 checkout -q FETCH_HEAD; }
get engine CodenameCrew/CodenameEngine 9757b002bdc7fbd8ac71e7ac5c3ee0ac7e9236f8
get openfl CodenameCrew/cne-openfl d97b17208de04d6a124f8f939457a4346ed204b3
get flixel CodenameCrew/cne-flixel 38c0f548e678714b2885f710c2b4454fa2ce7058
get addons CodenameCrew/cne-flixel-addons 5279c743824d4775eb7c916e266e6e682678c4e5
get flxanimate CodenameCrew/cne-flxanimate 83663e8a2520cc1505ae4c2de7c5d330c8ae628a
get hsi CodenameCrew/hscript-improved e4861a606aa537d302970667bc3621b4bb420f07
get ws ianharrigan/hxWebSockets 264e1a630b15c8f28f3407dbded16c8dc20db796
get markdown dpeek/haxe-markdown d4f20e8680441b1e3214b0e531307b3094283ed0
# work on copies, with the temporary PS4 changes applied
rm -rf w cne-out; mkdir -p w/e w/f
cp -r engine/source w/e/
cp -r flixel/flixel flixel/assets w/f/
python3 "$HERE/adapt.py" w/e w/f
python3 "$HERE/modfix.py" "$HERE" w/f w/e
HXCPP=$PWD/hxcpp HAXE_STD_PATH=$PWD/haxe/std haxe/haxe -cp "$HERE/src" "$HERE/engine.hxml" || echo "haxe exited non-zero after code generation"
test -f cne-out/src/funkin/backend/system/Main.cpp && test -f cne-out/src/__main__.cpp
bash "$HERE/optimize.sh"
