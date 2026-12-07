# -*- coding: utf-8 -*-

from mod.common.mod import Mod
import mod.server.extraServerApi as serverApi


@Mod.Binding(name="MedievalGlassCtm", version="1.0.0")
class MedievalGlassMod(object):

    @Mod.InitServer()
    def server_init(self):
        serverApi.RegisterSystem(
            "MedievalGlassCtm",
            "MedievalGlassServer",
            "medievalGlassScripts.server.MedievalGlassServerSystem"
        )

    @Mod.DestroyServer()
    def server_destroy(self):
        pass

