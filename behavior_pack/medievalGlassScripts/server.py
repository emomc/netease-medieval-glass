# -*- coding: utf-8 -*-

import mod.server.extraServerApi as serverApi


ServerSystem = serverApi.GetServerSystemCls()
NAMESPACE = "emomcemczhshjbl"
VERTICAL_CTM_STATE = NAMESPACE + ":ctm_index"
EIGHTWAY_CTM_PAGE = NAMESPACE + ":ctm_page"
EIGHTWAY_CTM_SLOT = NAMESPACE + ":ctm_slot"
CARDINAL_STATE = "minecraft:cardinal_direction"

VERTICAL_PANES = set((
    "leaded_glass_pane",
    "ring_leaded_glass_pane",
    "midland_leaded_glass_pane",
    "gufy_leaded_glass_pane",
    "avalon_leaded_glass_pane",
    "oakfield_leaded_glass_pane",
    "crystal_leaded_glass_pane",
    "coral_leaded_glass_pane",
    "sunrise_leaded_glass_pane",
    "sacred_leaded_glass_pane",
    "imperial_leaded_glass_pane"
))

EIGHTWAY_PANES = set((
    "white_leaded_glass_pane",
    "light_gray_leaded_glass_pane",
    "gray_leaded_glass_pane",
    "black_leaded_glass_pane",
    "brown_leaded_glass_pane",
    "red_leaded_glass_pane",
    "orange_leaded_glass_pane",
    "yellow_leaded_glass_pane",
    "lime_leaded_glass_pane",
    "green_leaded_glass_pane",
    "cyan_leaded_glass_pane",
    "light_blue_leaded_glass_pane",
    "blue_leaded_glass_pane",
    "purple_leaded_glass_pane",
    "magenta_leaded_glass_pane",
    "pink_leaded_glass_pane",
    "spruce_framed_glass_pane",
    "oak_framed_glass_pane",
    "birch_framed_glass_pane",
    "jungle_framed_glass_pane",
    "acacia_framed_glass_pane",
    "dark_oak_framed_glass_pane",
    "mangrove_framed_glass_pane",
    "cherry_framed_glass_pane",
    "crimson_framed_glass_pane",
    "warped_framed_glass_pane",
    "bamboo_framed_glass_pane",
    "pale_oak_framed_glass_pane"
))

MASK_TO_INDEX = {
    0: 0, 4: 1, 68: 2, 64: 3, 20: 4, 80: 5, 21: 6, 84: 7,
    87: 8, 93: 9, 245: 10, 215: 11, 16: 12, 28: 13, 124: 14,
    112: 15, 5: 16, 65: 17, 69: 18, 81: 19, 213: 20, 117: 21,
    125: 22, 95: 23, 17: 24, 31: 25, 255: 26, 241: 27, 29: 28,
    116: 29, 23: 30, 92: 31, 247: 32, 223: 33, 119: 34, 221: 35,
    1: 36, 7: 37, 199: 38, 193: 39, 71: 40, 209: 41, 197: 42,
    113: 43, 253: 44, 127: 45, 85: 46
}


def _add(pos, offset):
    return (
        pos[0] + offset[0],
        pos[1] + offset[1],
        pos[2] + offset[2]
    )


def _axis(direction):
    if direction in ("north", "south"):
        return "x"
    if direction in ("east", "west"):
        return "z"
    return None


def _horizontal_steps(direction):
    # The positive step follows increasing texture X after model rotation.
    if direction == "south":
        return ((-1, 0, 0), (1, 0, 0))
    if direction == "north":
        return ((1, 0, 0), (-1, 0, 0))
    if direction == "east":
        return ((0, 0, 1), (0, 0, -1))
    if direction == "west":
        return ((0, 0, -1), (0, 0, 1))
    return (None, None)


class MedievalGlassServerSystem(ServerSystem):

    def __init__(self, namespace, system_name):
        ServerSystem.__init__(self, namespace, system_name)
        self._level_id = serverApi.GetLevelId()
        factory = serverApi.GetEngineCompFactory()
        self._block_info = factory.CreateBlockInfo(self._level_id)
        self._block_state = factory.CreateBlockState(self._level_id)
        self._queued_updates = {}
        self._server_tick = 0
        self._is_refreshing = False

        engine_namespace = serverApi.GetEngineNamespace()
        engine_system = serverApi.GetEngineSystemName()
        self.ListenForEvent(
            engine_namespace, engine_system,
            "EntityPlaceBlockAfterServerEvent", self, self._on_block_placed
        )
        self.ListenForEvent(
            engine_namespace, engine_system,
            "BlockRemoveServerEvent", self, self._on_block_removed
        )
        self.ListenForEvent(
            engine_namespace, engine_system,
            "BlockNeighborChangedServerEvent", self, self._on_neighbor_changed
        )
        self.ListenForEvent(
            engine_namespace, engine_system,
            "OnScriptTickServer", self, self._on_server_tick
        )

    def Destroy(self):
        self.UnListenAllEvents()

    def _on_block_placed(self, args):
        if self._is_refreshing:
            return
        pos = self._event_pos(args)
        if pos is None:
            return
        dimension_id = self._event_dimension(args)
        self._queue_update(pos, dimension_id)

    def _on_block_removed(self, args):
        if self._is_refreshing:
            return
        pos = self._event_pos(args)
        if pos is None:
            return
        self._queue_update(pos, self._event_dimension(args))

    def _on_neighbor_changed(self, args):
        if self._is_refreshing:
            return
        pos = self._event_pos(args)
        if pos is None:
            return
        dimension_id = self._event_dimension(args)
        self._queue_update(pos, dimension_id)

    def _queue_update(self, pos, dimension_id):
        key = (pos[0], pos[1], pos[2], dimension_id)
        due_tick = self._server_tick + 2
        queued = self._queued_updates.get(key)
        if queued is None:
            self._queued_updates[key] = [due_tick, 10]
        else:
            queued[0] = min(queued[0], due_tick)
            queued[1] = 10

    def _on_server_tick(self, args=None):
        self._server_tick += 1
        for key in list(self._queued_updates.keys()):
            queued = self._queued_updates.get(key)
            if queued is None or queued[0] > self._server_tick:
                continue

            self._is_refreshing = True
            try:
                self._update_around((key[0], key[1], key[2]), key[3])
            finally:
                self._is_refreshing = False

            retries_left = queued[1] - 1
            if retries_left <= 0:
                if self._queued_updates.get(key) is queued:
                    del self._queued_updates[key]
            else:
                queued[0] = self._server_tick + 2
                queued[1] = retries_left

    def _event_dimension(self, args):
        return args.get("dimensionId", args.get("dimension", 0))

    def _event_pos(self, args):
        for key in ("pos", "blockPos"):
            value = args.get(key)
            if isinstance(value, dict):
                x = value.get("x", value.get("posX"))
                y = value.get("y", value.get("posY"))
                z = value.get("z", value.get("posZ"))
                if x is not None and y is not None and z is not None:
                    return (int(x), int(y), int(z))
            elif isinstance(value, (tuple, list)) and len(value) >= 3:
                return (int(value[0]), int(value[1]), int(value[2]))

        x = args.get("x", args.get("posX"))
        y = args.get("y", args.get("posY"))
        z = args.get("z", args.get("posZ"))
        if x is None or y is None or z is None:
            return None
        return (int(x), int(y), int(z))

    def _update_around(self, center, dimension_id):
        positions = [center]
        seen = set((center,))
        for vertical in (-1, 0, 1):
            for horizontal in (-1, 0, 1):
                candidates = (
                    (center[0] + horizontal, center[1] + vertical, center[2]),
                    (center[0], center[1] + vertical, center[2] + horizontal)
                )
                for pos in candidates:
                    if pos not in seen:
                        seen.add(pos)
                        positions.append(pos)
        for pos in positions:
            self._update_pane(pos, dimension_id)

    def _get_block_name(self, pos, dimension_id):
        block = self._block_info.GetBlockNew(pos, dimension_id)
        if not block:
            return None
        return block.get("name") or block.get("fullName")

    def _get_states(self, pos, dimension_id):
        states = self._block_state.GetBlockStates(pos, dimension_id)
        if states is None:
            return {}
        return states

    def _connects(self, pos, dimension_id, full_name, axis):
        if self._get_block_name(pos, dimension_id) != full_name:
            return False
        states = self._get_states(pos, dimension_id)
        return _axis(states.get(CARDINAL_STATE)) == axis

    def _update_pane(self, pos, dimension_id):
        full_name = self._get_block_name(pos, dimension_id)
        if not full_name or not full_name.startswith(NAMESPACE + ":"):
            return

        block_id = full_name.split(":", 1)[1]
        if block_id not in VERTICAL_PANES and block_id not in EIGHTWAY_PANES:
            return

        states = self._get_states(pos, dimension_id)
        direction = states.get(CARDINAL_STATE)
        pane_axis = _axis(direction)
        if pane_axis is None:
            return

        up = self._connects(_add(pos, (0, 1, 0)), dimension_id, full_name, pane_axis)
        down = self._connects(_add(pos, (0, -1, 0)), dimension_id, full_name, pane_axis)
        if block_id in VERTICAL_PANES:
            if up and down:
                index = 2
            elif down:
                index = 1
            elif up:
                index = 3
            else:
                index = 0
        else:
            left_step, right_step = _horizontal_steps(direction)
            left = self._connects(_add(pos, left_step), dimension_id, full_name, pane_axis)
            right = self._connects(_add(pos, right_step), dimension_id, full_name, pane_axis)

            mask = 0
            if up:
                mask |= 1
            if right:
                mask |= 4
            if down:
                mask |= 16
            if left:
                mask |= 64
            if up and right and self._connects(
                    _add(_add(pos, (0, 1, 0)), right_step),
                    dimension_id, full_name, pane_axis):
                mask |= 2
            if down and right and self._connects(
                    _add(_add(pos, (0, -1, 0)), right_step),
                    dimension_id, full_name, pane_axis):
                mask |= 8
            if down and left and self._connects(
                    _add(_add(pos, (0, -1, 0)), left_step),
                    dimension_id, full_name, pane_axis):
                mask |= 32
            if up and left and self._connects(
                    _add(_add(pos, (0, 1, 0)), left_step),
                    dimension_id, full_name, pane_axis):
                mask |= 128
            index = MASK_TO_INDEX[mask]

        if block_id in VERTICAL_PANES:
            if states.get(VERTICAL_CTM_STATE) == index:
                return
            states[VERTICAL_CTM_STATE] = index
        else:
            page = index // 16
            slot = index % 16
            if (states.get(EIGHTWAY_CTM_PAGE) == page and
                    states.get(EIGHTWAY_CTM_SLOT) == slot):
                return
            states[EIGHTWAY_CTM_PAGE] = page
            states[EIGHTWAY_CTM_SLOT] = slot
        self._block_state.SetBlockStates(pos, states, dimension_id)
