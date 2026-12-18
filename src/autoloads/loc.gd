extends Node
## Autoload Loc: Complete Bilingual Localization (Vietnamese VI / English EN) for SHIFTWARD v0.4.
## Uses bundled Be Vietnam Pro TTF fonts for razor-sharp Vietnamese diacritics on Desktop & WebGL2.

signal language_changed(lang: String)

var lang: String = "VI" # Default to Vietnamese for instant user playtest; 1-click toggle to EN!

const STRINGS: Dictionary = {
	# --- Title Screen ---
	"title_kicker": {
		"EN": "HOLO 3D TCG  •  2.5D PLY2D VOXEL SLICES  •  6x6 TECTONIC TD",
		"VI": "THẺ BÀI HOLO 3D  •  NHÂN VẬT 2.5D PLY2D  •  CHIẾN THUẬT TRƯỢT BÀN 6x6",
	},
	"title_subtitle": {
		"EN": "LEGENDS OF THE FAULTLINE",
		"VI": "HUYỀN THOẠI ĐỨT GÃY",
	},
	"title_pitch": {
		"EN": "Deploy [HIGH] ranged & [PATH] Vanguard Legends — or slide the 6x6 stone viaduct mid-wave to drag pinned foes into a Faultline Overclock x3.0–6.0!",
		"VI": "Triển khai Huyền Thoại [CAO] & Tiên Phong [ĐƯỜNG] — hoặc trượt bàn đá 6x6 ngay giữa trận để kéo cả bầy quái vào vùng Quá Tải x3.0–6.0!",
	},
	"btn_play_campaign": {
		"EN": "PLAY CAMPAIGN (5 WAVES)",
		"VI": "CHƠI CHIẾN DỊCH (5 ĐỢT)",
	},
	"btn_binder": {
		"EN": "COLLECTION BINDER (360° HOLO)",
		"VI": "BỘ SƯU TẬP THẺ HOLO 360°",
	},
	"btn_how_to_play": {
		"EN": "HOW TO PLAY (GUIDE)",
		"VI": "HƯỚNG DẪN CHƠI NHANH",
	},
	"title_pill_top": {
		"EN": "HOLO POM+GGX CARDS  •  2.5D PLY2D LEGENDS  •  100% SINGLE-PLAYER",
		"VI": "THẺ HOLO 3D POM+GGX  •  2.5D PLY2D  •  100% SINGLE-PLAYER KHÔNG P2W",
	},
	"title_badge_bot": {
		"EN": "SHIFTWARD v0.4  |  6 HOLO LEGENDS · 6 ELEMENTS  |  5 WAVES + BOSS",
		"VI": "SHIFTWARD v0.4  |  6 HUYỀN THOẠI HOLO · 6 HỆ  |  5 ĐỢT + TRÙM",
	},
	"title_foot": {
		"EN": "Drag or Click-to-Target  |  V: 2.15x X-Ray  |  Space: Pause  |  Z: Undo",
		"VI": "Kéo hoặc Bấm chọn ô  |  V: X-Ray 2.15x  |  Space: Dừng  |  Z: Hoàn tác",
	},

	# --- Top Bar & HUD ---
	"hp_fmt": { "EN": "HP %d/%d", "VI": "Máu %d/%d" },
	"gold_fmt": { "EN": "Gold %d", "VI": "Vàng %d" },
	"wave_fmt": { "EN": "Wave %d/%d", "VI": "Đợt %d/%d" },
	"relics_none": { "EN": "Relics: None (W3)", "VI": "Di Vật: Chưa (Đ3)" },
	"relics_fmt": { "EN": "Relics: %s", "VI": "Di Vật: %s" },
	"btn_skip_hint": { "EN": "Skip Hint", "VI": "Ẩn Gợi Ý" },
	"btn_binder_short": { "EN": "Binder", "VI": "Bộ Thẻ" },
	"btn_menu": { "EN": "Menu", "VI": "Menu" },
	"btn_undo": { "EN": "< Undo Move (Z)", "VI": "< Hoàn Tác (Z)" },
	"energy_fmt": { "EN": "Energy: %d / %d", "VI": "Năng Lượng: %d / %d" },
	"shifts_fmt": { "EN": "Shifts: %d / %d", "VI": "Lượt Trượt: %d / %d" },
	"piles_fmt": { "EN": "Draw: %d | Disc: %d | Deck: %d", "VI": "Rút: %d | Bỏ: %d | Bộ: %d" },
	"start_wave_fmt": { "EN": "START\nWAVE %d", "VI": "BẮT ĐẦU\nĐỢT %d" },
	"combat_prog_fmt": { "EN": "COMBAT\n%d / %d", "VI": "GIAO TRANH\n%d / %d" },

	# --- Status Pills & Tutorial Hints ---
	"hint_1": {
		"EN": "HINT 1/2: Drop QINGLING or VESPERA on (3,4) -> Start Wave!",
		"VI": "GỢI Ý 1/2: Đặt QINGLING hoặc VESPERA lên (3,4) -> Bắt Đầu!",
	},
	"hint_2": {
		"EN": "HINT 2/2: Drag card to Row 4 Left <> (OVERCLOCK x3!)",
		"VI": "GỢI Ý 2/2: Kéo thẻ vào Ray Trái Hàng 4 <> (QUÁ TẢI x3!)",
	},
	"status_paused": { "EN": "PAUSED (Space)", "VI": "TẠM DỪNG (Space)" },
	"status_prep": { "EN": "PREP — Deploy, Awaken or Shift | V: X-Ray", "VI": "CHUẨN BỊ — Đặt, Thức Tỉnh, Trượt | V: X-Ray" },
	"status_combat_fmt": { "EN": "COMBAT — %d Hostiles | Overclocks: %d", "VI": "CHIẾN ĐẤU — %d Quái | Quá Tải: %d" },
	"xray_banner": {
		"EN": "2.15x VERTICAL PIXEL SLICE X-RAY MODE  [PRESS V TO EXIT]",
		"VI": "CHẾ ĐỘ X-RAY TÁCH LỚP VOXEL 2.15x  [NHẤN V ĐỂ THOÁT]",
	},

	# --- Left Sidebar Rules & Controls ---
	"rules_bbcode": {
		"EN": "[color=#2EE6D6][b]LEGENDS DUAL-CAST RULES[/b][/color]\n• [color=#FF9E2C][b][HIGH] / [PATH][/b][/color]: Deploy on Slab or Path (Vanguards block & drag foes on Shift!).\n• [color=#FFF2C2][b]AWAKEN[/b][/color]: Drop duplicate Legend -> Lv2 Holo (+35%) -> Lv3 Prism (+85%).\n• [color=#2EE6D6][b]SHIFT[/b][/color]: Drop ANY card on teal [b]Rail <>[/b] or [b]2x2 Pivot[/b].\n• [color=#FF9E2C][b]OVERCLOCK[/b][/color]: Shift into [b]3 diff Elements[/b] (AETHER = Wildcard) -> x3-6 DMG + Ult!",
		"VI": "[color=#2EE6D6][b]LUẬT CHƠI DUAL-CAST v0.4[/b][/color]\n• [color=#FF9E2C][b][CAO] / [ĐƯỜNG][/b][/color]: Đặt trên Bệ Đá hoặc Lối Đi (Tiên Phong ghìm quái & kéo theo khi trượt!).\n• [color=#FFF2C2][b]THỨC TỈNH[/b][/color]: Thả thẻ trùng lên nhau -> Lv2 Holo (+35%) -> Lv3 Prism (+85%).\n• [color=#2EE6D6][b]TRƯỢT BÀN[/b][/color]: Kéo BẤT KỲ thẻ nào vào [b]Ray <>[/b] hoặc [b]Xoay 2x2[/b].\n• [color=#FF9E2C][b]QUÁ TẢI x3-6[/b][/color]: Trượt ghép [b]3 Hệ khác nhau[/b] (AETHER vạn năng) -> Tung Tuyệt Kỹ!",
	},
	"controls_bbcode": {
		"EN": "[color=#94A3B8][b]CONTROLS[/b][/color]\n• [b]V[/b]: 2.15x X-Ray | [b]B[/b]: Binder\n• [b]Space[/b]: Pause | [b]1-3[/b]: Spd | [b]Z[/b]: Undo",
		"VI": "[color=#94A3B8][b]PHÍM TẮT[/b][/color]\n• [b]V[/b]: X-Ray 2.15x | [b]B[/b]: Bộ Thẻ\n• [b]Space[/b]: Dừng | [b]1-3[/b]: Tốc độ | [b]Z[/b]: Hoàn tác",
	},
	"combat_log_hdr": { "EN": "[color=#94A3B8][b]COMBAT LOG[/b][/color]", "VI": "[color=#94A3B8][b]NHẬT KÝ TRẬN ĐẤU[/b][/color]" },

	# --- Pause Menu ---
	"pause_title": { "EN": "TACTICAL PAUSE", "VI": "TẠM DỪNG CHIẾN THUẬT" },
	"btn_resume": { "EN": "RESUME BATTLE", "VI": "TIẾP TỤC TRẬN ĐẤU" },
	"btn_restart": { "EN": "RESTART RUN", "VI": "CHƠI LẠI TỪ ĐẦU" },
	"btn_title": { "EN": "TITLE SCREEN", "VI": "MÀN HÌNH CHÍNH" },

	# --- Booster Pack Reward Overlay ---
	"booster_title_fmt": {
		"EN": "WAVE %d CLEARED — OPEN HOLO BOOSTER PACK!",
		"VI": "VƯỢT ĐỢT %d — MỞ GÓI THẺ HOLO BOOSTER!",
	},
	"booster_sub": {
		"EN": "Click packs to reveal Holo Finish & Tectonic Seal, then claim 1 card into your Deck & Collection Binder!",
		"VI": "Bấm xé gói để lật Hạng Bề Mặt Holo & Ấn Địa Chấn, sau đó chọn 1 thẻ vào Bộ Bài & Bộ Sưu Tập!",
	},
	"btn_reveal_all": { "EN": "REVEAL ALL PACKS", "VI": "MỞ HẾT 3 GÓI THẺ" },
	"btn_claim_card": { "EN": "CLAIM CARD", "VI": "NHẬN THẺ NÀY" },
	"btn_skip_draft": { "EN": "SKIP PACK  (+2 Core HP & +15 Gold)", "VI": "BỎ QUA  (+2 Máu Lõi & +15 Vàng)" },
	"pack_sealed_tap": { "EN": "TAP TO TEAR\nBOOSTER PACK", "VI": "BẤM ĐỂ XÉ\nGÓI THẺ HOLO" },

	# --- Binder & 360 Collector Inspector ---
	"binder_title_fmt": {
		"EN": "LEGENDS COLLECTION BINDER  (%d / 6 OWNED  •  %d HEIRLOOMS)",
		"VI": "BỘ SƯU TẬP HUYỀN THOẠI  (%d / 6 SỞ HỮU  •  %d DI SẢN 24K)",
	},
	"binder_sub": {
		"EN": "100% Single-Player Ownership (0% P2W). Click any owned Legend to launch the 360° Holo 3D POM + GGX Collector Inspector!",
		"VI": "100% Single-Player (0% P2W). Bấm vào bất kỳ Huyền Thoại nào để mở Kính Soi Thẻ Holo 3D POM + GGX 360°!",
	},
	"binder_back": { "EN": "CLOSE BINDER", "VI": "ĐÓNG BỘ SƯU TẬP" },
	"insp_hint": {
		"EN": "Move mouse over card to tilt 3D Parallax & GGX light. Switch Finish Tiers or Flip to inspect Card Back!",
		"VI": "Di chuột lên thẻ để nghiêng hiệu ứng 3D POM & ánh sáng GGX. Đổi 5 hạng bề mặt hoặc lật mặt sau thẻ!",
	},
	"btn_flip_card": { "EN": "FLIP FRONT / BACK", "VI": "LẬT MẶT TRƯỚC / SAU" },
	"btn_back_binder": { "EN": "< BACK TO BINDER", "VI": "< QUAY LẠI BỘ SƯU TẬP" },
	"finish_0": { "EN": "Lv1 PBR", "VI": "Lv1 PBR" },
	"finish_1": { "EN": "SAR Etch", "VI": "Vân Lụa SAR" },
	"finish_2": { "EN": "Cosmos", "VI": "Holo Sao" },
	"finish_3": { "EN": "SSR Prism", "VI": "SSR Cầu Vồng" },
	"finish_4": { "EN": "24K Gold", "VI": "Vàng 24K" },

	# --- Relic & End Screen + Heirloom Engraving ---
	"relic_title": { "EN": "TECTONIC RELIC VAULT — CHOOSE 1 RELIC", "VI": "KHO DI VẬT ĐỊA CHẤN — CHỌN 1 DI VẬT" },
	"relic_sub": { "EN": "Wave 4 Siege & Wave 5 Mini-Boss Anchor Brute lie ahead. Empower your Legends!", "VI": "Đợt 4 Công Thành & Trùm Đợt 5 đang tiến tới. Cường hóa đội hình Huyền Thoại!" },
	"btn_equip_relic": { "EN": "EQUIP RELIC", "VI": "TRANG BỊ DI VẬT" },
	"victory_title": { "EN": "CITADEL SECURED — VICTORY!", "VI": "BẢO VỆ THÀNH LŨY — CHIẾN THẮNG!" },
	"defeat_title": { "EN": "CORE BREACHED — DEFEAT", "VI": "LÕI BỊ PHÁ VỠ — THẤT BẠI" },
	"heirloom_hdr": {
		"EN": "ENGRAVE 1 MVP LEGEND AS A PERMANENT 24K GOLD HEIRLOOM:",
		"VI": "KHẮC VĨNH VIỄN 1 HUYỀN THOẠI CHỦ LỰC THÀNH THẺ DI SẢN VÀNG 24K:",
	},
	"btn_engrave": { "EN": "ENGRAVE 24K GOLD", "VI": "KHẮC VÀNG 24K" },
	"heirloom_done": {
		"EN": "24K GOLD HEIRLOOM ENGRAVED IN BINDER! It can now appear in future Booster Packs!",
		"VI": "ĐÃ KHẮC THẺ DI SẢN VÀNG 24K VÀO BỘ SƯU TẬP! Lá thẻ này sẽ xuất hiện trong Gói Booster các ván sau!",
	},
	"btn_play_again": { "EN": "PLAY AGAIN (NEW SEED)", "VI": "CHƠI VÁN MỚI" },
	"btn_copy_json": { "EN": "COPY TELEMETRY JSON", "VI": "SAO CHÉP CHỈ SỐ JSON" },

	# --- Card Badges & Slot Tags ---
	"slot_high": { "EN": "HIGH", "VI": "CAO" },
	"slot_path": { "EN": "PATH", "VI": "ĐƯỜNG" },
	"mode_deploy": { "EN": "DEPLOY", "VI": "TRIỂN KHAI" },
	"mode_awaken": { "EN": "AWAKEN", "VI": "THỨC TỈNH" },
	"mode_shift": { "EN": "SHIFT", "VI": "TRƯỢT" },
	"vec_row": { "EN": "ROW", "VI": "HÀNG" },
	"vec_pivot": { "EN": "2x2", "VI": "2x2" },
	"vec_any": { "EN": "ANY", "VI": "TỰ DO" },
	"cutin_sub": { "EN": "FAULTLINE OVERCLOCK ULTIMATE", "VI": "TUYỆT KỸ QUÁ TẢI ĐỨT GÃY" },

	# --- Targeting & Recall ---
	"tgt_first": { "EN": "First", "VI": "Đầu tiên" },
	"tgt_strongest": { "EN": "Strongest", "VI": "Mạnh nhất" },
	"tgt_weakest": { "EN": "Weakest", "VI": "Yếu nhất" },
	"tgt_closest": { "EN": "Closest", "VI": "Gần nhất" },
	"btn_targeting": { "EN": "Target: %s", "VI": "Mục tiêu: %s" },
	"btn_recall_prep": { "EN": "Recall (+%dE)", "VI": "Thu hồi (+%dE)" },
	"btn_recall_combat": { "EN": "Recall (+15G)", "VI": "Thu hồi (+15V)" },
	"btn_recall_garrison": { "EN": "Garrison (Fixed)", "VI": "Đồn Trú (Cố định)" },
	"tip_recall_garrison": {
		"EN": "Starter garrison unit — slide its stone slab to reposition",
		"VI": "Đơn vị đồn trú khởi đầu — hãy trượt khối đá để dịch chuyển",
	},
	"toast_recalled": { "EN": "%s recalled (%s · %s)", "VI": "Đã thu hồi %s (%s · %s)" },
	"toast_recalled_e": { "EN": "+%dE", "VI": "+%dE" },
	"toast_recalled_g": { "EN": "+%dG", "VI": "+%dV" },
	"toast_recalled_hand": { "EN": "Hand", "VI": "Tay bài" },
	"toast_recalled_discard": { "EN": "Discard", "VI": "Bài bỏ" },
	"toast_targeting_changed": { "EN": "%s -> Target: %s", "VI": "%s -> Mục tiêu: %s" },

	# --- Prep Mulligan ---
	"btn_mulligan": { "EN": "Mulligan 1×", "VI": "Đổi Bài 1×" },
	"btn_mulligan_used": { "EN": "Mulligan Used", "VI": "Đã Đổi Bài" },
	"toast_mulligan": { "EN": "Redrew %d fresh cards!", "VI": "Đã xáo lại %d lá bài mới!" },

	# --- Next-Wave Preview & Boss Telegraph ---
	"next_wave_hdr": { "EN": "NEXT · W%d", "VI": "ĐỢT KẾ · W%d" },
	"next_wave_final": { "EN": "FINAL WAVE · ALL OUT", "VI": "ĐỢT CUỐI · DỐC TOÀN LỰC" },
	"boss_telegraph_warn": {
		"EN": "WARNING! BOSS LOCKING ROW %d — SHIFT NOW!",
		"VI": "CẢNH BÁO! BOSS SẮP KHÓA HÀNG %d — TRƯỢT NGAY!",
	},
	"enemy_crawler": { "EN": "Crawler", "VI": "Bọ Đá" },
	"enemy_sprinter": { "EN": "Sprinter", "VI": "Tốc Hỏa" },
	"enemy_golem": { "EN": "Golem", "VI": "Khôi Lỗi" },
	"enemy_anchor_brute": { "EN": "Anchor Brute", "VI": "Trùm Mỏ Neo" },

	# --- Pause / Settings Accessibility & Audio ---
	"lbl_settings_hdr": { "EN": "AUDIO & ACCESSIBILITY", "VI": "ÂM THANH & HỖ TRỢ" },
	"lbl_bgm_vol": { "EN": "Music Volume", "VI": "Nhạc Nền" },
	"lbl_sfx_vol": { "EN": "SFX Volume", "VI": "Âm Thanh SFX" },
	"lbl_shake_strength": { "EN": "Screen Shake", "VI": "Rung Màn Hình" },
	"lbl_reduce_flash": { "EN": "Reduce Flashing", "VI": "Giảm Chớp Sáng" },
	"opt_off": { "EN": "OFF", "VI": "Tắt" },
	"opt_half": { "EN": "50%", "VI": "50%" },
	"opt_full": { "EN": "100%", "VI": "100%" },
	"opt_on": { "EN": "ON", "VI": "Bật" },
}

const SEAL_DESC: Dictionary = {
	"SWIFT":      { "EN": "SWIFT (-1 Energy Cost)", "VI": "THẦN TỐC (-1 Năng Lượng)" },
	"VOLTAIC":    { "EN": "VOLTAIC (+1 Chain Bounce)", "VI": "LÔI ĐIỆN (+1 Sét Lan)" },
	"COOLING":    { "EN": "COOLING (Free Heat Shift)", "VI": "LÀM MÁT (Trượt 0 Nhiệt)" },
	"RESONANT":   { "EN": "RESONANT (+1s Overclock)", "VI": "CỘNG HƯỞNG (+1s Quá Tải)" },
	"BULWARK":    { "EN": "BULWARK (+1 Block, +25% DEF)", "VI": "THÀNH LŨY (+1 Chặn, +25% Thủ)" },
	"BLOODFORGE": { "EN": "BLOODFORGE (+20% ATK)", "VI": "HUYẾT RÈN (+20% Công)" },
}

const LEGEND_VI: Dictionary = {
	"L01": { "title": "Huyết Long Kiếm Vũ", "build": "[ĐƯỜNG] Chặn 2 quái, chém lan +4 Thiêu Đốt & đốt hàng [Nhiệt].", "shift": "Trượt Hàng (+14 ST & +3 Thiêu Đốt toàn hàng).", "ult": "BÙNG NỔ HỎA LONG" },
	"L02": { "title": "Hắc Long Vương Hậu", "build": "[CAO] Sét chuỗi vực thẳm (+3 mục tiêu, mạnh hơn với quái Chậm).", "shift": "Trượt Hàng (Gây [Sốc Điện] 2.8s toàn hàng).", "ult": "HÀNG RÀO LÔI ĐIỆN" },
	"L03": { "title": "Ngọc Long Xạ Thủ", "build": "[CAO] Súng song nòng phá -4.5 Giáp mỗi phát (âm tới -35 Giáp!).", "shift": "Trượt Hàng (Phá -8 Giáp quái dọc hàng).", "ult": "ĐẠI HỒNG THỦY AXIT" },
	"L04": { "title": "Thanh Long Kiếm Sư", "build": "[CAO] Phi kiếm băng diện rộng (Làm Chậm 35%). Tuyệt kỹ Đóng Băng.", "shift": "Xoay 2x2 90° (Làm Chậm quái lân cận 2.8s).", "ult": "BĂNG PHONG TUYỆT ĐỐI" },
	"L05": { "title": "Chủ Nhân Khóa Gương", "build": "[ĐƯỜNG] Chặn 2 quái, phản 14 ST Gương & kéo quái khi trượt!", "shift": "Xoay 2x2 90° (0 Nhiệt + Hồi 35% Máu Tiên Phong).", "ult": "KHÓA GƯƠNG ĐỊA CHẤN" },
	"L06": { "title": "Nhật Thực Hắc Diện", "build": "[CAO] Hệ Vạn Năng ghép mọi Quá Tải! x1.35 Liên Kết.", "shift": "Trượt Hàng HOẶC Xoay 2x2 (0 Nhiệt).", "ult": "KỲ DỊ NHẬT THỰC" },
	"C05": { "name": "Tia Lửa Đứt Gãy", "build": "Nổ toàn hàng 30 ST. Rút 1 thẻ nếu đang [Quá Tải].", "shift": "Trượt Hàng (Không tăng [Nhiệt])." },
	"C06": { "name": "Sóng Địa Chấn", "build": "Nhận +1 Lượt Trượt và +1 Năng Lượng.", "shift": "Xoay 2x2 90° (Không tăng [Nhiệt])." },
	"C07": { "name": "Xung Kích Liên Kết", "build": "Kéo dài [Quá Tải] +2.5s & giật 24 ST quanh cụm.", "shift": "Trượt Hàng (Gây [Sốc Điện] 3s)." },
	"C08": { "name": "Bản Vẽ Chiến Thuật", "build": "Rút 2 thẻ bài và nhận +1 Năng Lượng.", "shift": "Xoay 2x2 90° (Làm Chậm quái gần)." },
	"C09": { "name": "Trải Dầu Nóng", "build": "Phủ [Dầu] lên ô Đường (-20% Tốc, +35% ST Hỏa).", "shift": "Trượt Hàng (+12 ST toàn hàng)." },
	"C10": { "name": "Khắc Ấn Gia Tốc", "build": "Khắc [Gia Tốc] lên ô Bệ Đá (+28% Tốc Đánh).", "shift": "Xoay 2x2 90° (Không tăng [Nhiệt])." },
}


func t(key: String) -> String:
	if STRINGS.has(key):
		var d: Dictionary = STRINGS[key]
		return String(d.get(lang, d.get("EN", key)))
	return key


func tf(key: String, args: Array) -> String:
	return t(key) % args


func toggle_language() -> void:
	lang = "EN" if lang == "VI" else "VI"
	language_changed.emit(lang)


func set_language(new_lang: String) -> void:
	var norm := "VI" if new_lang.to_upper() == "VI" else "EN"
	if lang != norm:
		lang = norm
		language_changed.emit(lang)


func seal_label(seal_id: String) -> String:
	if seal_id == "" or not SEAL_DESC.has(seal_id):
		return ""
	return String(SEAL_DESC[seal_id].get(lang, seal_id))


func card_name(cdef: Dictionary) -> String:
	var cid := String(cdef.get("id", ""))
	if lang == "VI" and LEGEND_VI.has(cid) and (LEGEND_VI[cid] as Dictionary).has("name"):
		return String(LEGEND_VI[cid]["name"])
	return String(cdef.get("name", cid))


func legend_title(lid: String, fallback: String = "") -> String:
	if lang == "VI" and LEGEND_VI.has(lid) and (LEGEND_VI[lid] as Dictionary).has("title"):
		return String(LEGEND_VI[lid]["title"])
	return fallback


func card_build_desc(cdef: Dictionary) -> String:
	var cid := String(cdef.get("id", ""))
	if lang == "VI" and LEGEND_VI.has(cid) and (LEGEND_VI[cid] as Dictionary).has("build"):
		return String(LEGEND_VI[cid]["build"])
	return String(cdef.get("build_desc", ""))


func card_shift_desc(cdef: Dictionary) -> String:
	var cid := String(cdef.get("id", ""))
	if lang == "VI" and LEGEND_VI.has(cid) and (LEGEND_VI[cid] as Dictionary).has("shift"):
		return String(LEGEND_VI[cid]["shift"])
	return String(cdef.get("shift_desc", ""))


func legend_ult_name(lid: String, fallback: String) -> String:
	if lang == "VI" and LEGEND_VI.has(lid) and (LEGEND_VI[lid] as Dictionary).has("ult"):
		return String(LEGEND_VI[lid]["ult"])
	return fallback.replace("_", " ")


func element_name(tag: String) -> String:
	if lang == "EN":
		return tag
	match tag:
		"PYRO": return "HỎA"
		"VOLT": return "LÔI"
		"CRYO": return "BĂNG"
		"KINETIC": return "ĐỊA"
		"CORRODE": return "ĐỘC"
		"AETHER": return "HUYỀN"
	return tag


func targeting_mode_label(mode: String) -> String:
	match mode.to_upper():
		"STRONGEST": return t("tgt_strongest")
		"WEAKEST": return t("tgt_weakest")
		"CLOSEST": return t("tgt_closest")
		_: return t("tgt_first")


func enemy_short_name(enemy_id: String, fallback: String = "") -> String:
	var key := "enemy_" + enemy_id.to_lower()
	if STRINGS.has(key):
		return t(key)
	return fallback if fallback != "" else enemy_id
