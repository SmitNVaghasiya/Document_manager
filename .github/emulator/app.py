from lib import *
PKG = 'com.smitv.docvault'
sh('pm list packages | head -0; getprop ro.dalvik.vm.native.bridge')
with step('install old'):
    install('apk/old.apk')
    print(version(PKG))
with step('open old'):
    start(PKG, 10)
    print(screen())
with step('update'):
    stop(PKG)
    install('apk/new.apk', update=True)
    print(version(PKG))
with step('open new'):
    start(PKG, 10)
    print(screen())
    for n in nodes(): print(n)
done(PKG)
