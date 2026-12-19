extends Node
## Autoload Loc: Complete Bilingual Localization (Vietnamese VI / English EN) for SHIFTWARD.
## Uses bundled Be Vietnam Pro TTF fonts for razor-sharp Vietnamese diacritics on Desktop & WebGL2.

signal language_changed(lang: String)

var lang: String = "VI" # Default to Vietnamese for instant user playtest; 1-click toggle to EN!

const STRINGS: Dictionary = {
	# --- Title Screen ---
	"title_kicker": {
		"EN": "6×6 TECTONIC SLIDING DECKBUILDER  •  ELEMENTAL LEGENDS",
		"VI": "CHIẾN THUẬT THẺ BÀI TRƯỢT BÀN 6×6  •  HUYỀN THOẠI NGUYÊN TỐ",
	},
	"title_subtitle": {
		"EN": "LEGENDS OF THE FAULTLINE",
		"VI": "HUYỀN THOẠI ĐỨT GÃY",
	},
	"title_pitch": {
		"EN": "Deploy High Ground ranged & Vanguard Legends — or slide the 6×6 stone viaduct mid-wave to drag pinned foes into a Faultline Overclock ×3.0–6.0.",
		"VI": "Triển khai Huyền Thoại Hàng Cao & Tiên Phong — hoặc trượt bàn đá 6×6 ngay giữa trận để kéo nhóm quái vào vùng Quá Tải ×3.0–6.0.",
	},
	"btn_play_campaign": {
		"EN": "PLAY CAMPAIGN (5 WAVES)",
		"VI": "CHƠI CHIẾN DỊCH (5 ĐỢT)",
	},
	"btn_continue_run_fmt": {
		"EN": "CONTINUE RUN (WAVE %d)",
		"VI": "TIẾP TỤC VÁN DỞ (ĐỢT %d)",
	},
	"btn_continue_run_endless_fmt": {
		"EN": "CONTINUE ENDLESS (W%d)",
		"VI": "TIẾP TỤC VÔ TẬN (ĐỢT %d)",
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
		"EN": "SLIDING STONE VIADUCT  •  HOLOGRAPHIC LEGENDS",
		"VI": "BÀN ĐÁ ĐỊA CHẤN 6×6  •  HUYỀN THOẠI NGUYÊN TỐ",
	},
	"title_badge_bot": {
		"EN": "6 ELEMENTAL LEGENDS  |  5-WAVE CAMPAIGN + ENDLESS",
		"VI": "6 HUYỀN THOẠI NGUYÊN TỐ  |  5 ĐỢT CHIẾN DỊCH + VÔ TẬN",
	},
	"title_foot": {
		"EN": "Drag or Click-to-Target  |  V: X-Ray  |  H: Guide  |  Space: Pause",
		"VI": "Kéo hoặc Bấm chọn ô  |  V: X-Ray  |  H: Luật  |  Space: Dừng",
	},
	"btn_preview_xray": { "EN": "PREVIEW X-RAY LAYERS (V)", "VI": "XEM THỬ LỚP X-RAY (V)" },
	"btn_preview_xray_on": { "EN": "X-RAY LAYERS: ON (V)", "VI": "LỚP X-RAY: BẬT (V)" },
	"btn_slowmo_fmt": { "EN": "Slow-Mo: %s", "VI": "Làm Chậm: %s" },
	"btn_sfx_fmt": { "EN": "Audio: %s", "VI": "Âm Thanh: %s" },
	"btn_lang_short": { "EN": "LANG: EN", "VI": "NGÔN: VI" },
	"btn_lang_title": { "EN": "LANG: EN", "VI": "NGÔN NGỮ: VI" },

	# --- Top Bar & HUD ---
	"hp_fmt": { "EN": "HP %d/%d", "VI": "Máu %d/%d" },
	"gold_fmt": { "EN": "Gold %d", "VI": "Vàng %d" },
	"wave_fmt": { "EN": "Wave %d/%d", "VI": "Đợt %d/%d" },
	"relics_none": { "EN": "Relics: None (W2)", "VI": "Di Vật: Chưa (Đ2)" },
	"relics_fmt": { "EN": "Relics: %s", "VI": "Di Vật: %s" },
	"btn_skip_hint": { "EN": "Skip Hint", "VI": "Ẩn Gợi Ý" },
	"btn_binder_short": { "EN": "Binder", "VI": "Bộ Thẻ" },
	"btn_menu": { "EN": "Menu", "VI": "Menu" },
	"btn_guide_short": { "EN": "? (H)", "VI": "? (H)" },
	"top_xray": { "EN": "X-Ray", "VI": "X-Ray" },
	"top_xray_on": { "EN": "X-Ray 2x", "VI": "X-Ray 2x" },
	"top_slow": { "EN": "Slow", "VI": "Chậm" },
	"top_slow_pause": { "EN": "Pause", "VI": "Dừng" },
	"top_slow_off": { "EN": "Normal", "VI": "Thường" },
	"top_shake_on": { "EN": "Shake", "VI": "Rung" },
	"top_shake_half": { "EN": "Shk 50%", "VI": "Rung 50%" },
	"top_shake_pct_fmt": { "EN": "Shk %d%%", "VI": "Rung %d%%" },
	"top_shake_off": { "EN": "No Shk", "VI": "Tắt Rung" },
	"top_sfx_on": { "EN": "Audio", "VI": "Âm" },
	"top_sfx_off": { "EN": "Muted", "VI": "Tắt Âm" },
	"btn_undo": { "EN": "‹ Undo (Z)", "VI": "‹ Hoàn Tác (Z)" },
	"energy_fmt": { "EN": "Energy: %d / %d", "VI": "Năng Lượng: %d / %d" },
	"shifts_fmt": { "EN": "Shifts: %d / %d", "VI": "Lượt Trượt: %d / %d" },
	"piles_fmt": { "EN": "Draw: %d | Disc: %d | Deck: %d", "VI": "Rút: %d | Bỏ: %d | Bộ: %d" },
	"start_wave_fmt": { "EN": "START\nWAVE %d", "VI": "BẮT ĐẦU\nĐỢT %d" },
	"combat_prog_fmt": { "EN": "COMBAT\n%d / %d", "VI": "GIAO TRANH\n%d / %d" },

	# --- Status Pills & Tutorial Hints ---
	"hint_1": {
		"EN": "HINT 1/2: Drop a Legend onto the glowing gold slab",
		"VI": "GỢI Ý 1/2: Đặt Huyền Thoại vào ô vàng đang sáng",
	},
	"hint_2": {
		"EN": "HINT 2/2: Drag to Row 4 Left Rail (×3)",
		"VI": "GỢI Ý 2/2: Kéo Ray Trái Hàng 4",
	},
	"status_paused": { "EN": "PAUSED (Space)", "VI": "TẠM DỪNG (Space)" },
	"status_prep": { "EN": "PREP — Deploy or Shift  |  V: X-Ray", "VI": "CHUẨN BỊ — Đặt hoặc Trượt  |  V: X-Ray" },
	"status_combat_fmt": { "EN": "COMBAT — %d Foes | Overclocks: %d", "VI": "GIAO TRANH — %d Quái | Quá Tải: %d" },
	"xray_banner": {
		"EN": "X-RAY LAYER VIEW (2.15×)  [PRESS V TO EXIT]",
		"VI": "CHẾ ĐỘ SOI LỚP X-RAY (2.15×)  [NHẤN V ĐỂ THOÁT]",
	},

	# --- Left Sidebar Synergy / Relics & Rules ---
	"synergy_hdr": { "EN": "RELICS & TRIAD SYNERGY", "VI": "DI VẬT & HIỆP LỰC TAM HỆ" },
	"wave_chip_fmt": { "EN": "WAVE %d/%d", "VI": "ĐỢT %d/%d" },
	"wave_chip_endless_fmt": { "EN": "ENDLESS %d", "VI": "VÔ TẬN %d" },
	"wave_chip_foes_fmt": { "EN": "%d foes", "VI": "%d quái" },
	"wave_roster_close_tip": { "EN": "Click to inspect wave roster", "VI": "Bấm để xem đội hình quái" },
	"triad_chip_lbl": { "EN": "TRIAD", "VI": "TAM HỆ" },
	"triad_chip_ready": { "EN": "OK", "VI": "OK" },
	"triad_chip_ready_fmt": { "EN": "%d/3", "VI": "%d/3" },
	"tip_cam_zoom_out": { "EN": "Zoom Out (−)", "VI": "Thu Nhỏ (−)" },
	"tip_cam_zoom_in": { "EN": "Zoom In (+)", "VI": "Phóng To (+)" },
	"tip_cam_zoom_reset": { "EN": "Reset Zoom (0)", "VI": "Đặt Lại Góc Nhìn (0)" },
	"tip_cam_pitch": { "EN": "Cycle Camera Angle (C)", "VI": "Đổi Góc Nghiêng Camera (C)" },
	"relics_chip_empty": { "EN": "Relics: 0 (W2)", "VI": "Di vật: 0 (Đ2)" },
	"combat_log_title": { "EN": "LOG", "VI": "NHẬT KÝ" },
	"log_pill_btn": { "EN": "Log", "VI": "Nhật ký" },
	"insp_boss_tag": { "EN": "BOSS", "VI": "TRÙM" },
	"insp_enemy_body": {
		"EN": "[color=%s][b]%s[/b][/color]%s\n• HP: [b]%d / %d[/b]  |  Armor: [b]%d[/b]\n• Speed: [b]%.2f[/b]  |  Core DMG: [b]%d[/b]%s",
		"VI": "[color=%s][b]%s[/b][/color]%s\n• Máu: [b]%d / %d[/b]  |  Giáp: [b]%d[/b]\n• Tốc độ: [b]%.2f[/b]  |  ST Lõi: [b]%d[/b]%s",
	},
	"insp_relic_body": {
		"EN": "[color=%s][b]%s[/b][/color]\n%s",
		"VI": "[color=%s][b]%s[/b][/color]\n%s",
	},
	"insp_status_fmt": { "EN": "\n• Status: %s", "VI": "\n• Hiệu ứng: %s" },
	"status_burn": { "EN": "Burn", "VI": "Thiêu Đốt" },
	"status_slow": { "EN": "Slow", "VI": "Làm Chậm" },
	"status_freeze": { "EN": "Freeze", "VI": "Đóng Băng" },
	"status_shock": { "EN": "Shock", "VI": "Sốc Điện" },
	"status_stun": { "EN": "Stun", "VI": "Choáng" },
	"status_armor_shred": { "EN": "Armor Shred", "VI": "Phá Giáp" },
	"synergy_triad_ready": { "EN": "Triad Ready — Shift 3 Elements to Overclock!", "VI": "Sẵn sàng Tam Hệ — Trượt ghép 3 Hệ để Quá Tải!" },
	"synergy_triad_need": { "EN": "%d/3 Elements — Add different Elements for Overclock!", "VI": "%d/3 Hệ — Thêm Hệ khác để kích Quá Tải!" },
	"synergy_relics_hdr": { "EN": "RELICS", "VI": "DI VẬT" },
	"synergy_relics_empty": { "EN": "No Relics yet (Unlocks after Wave 2)", "VI": "Chưa có Di Vật (Mở khóa sau Đợt 2)" },
	"synergy_none_board": { "EN": "Board empty — Deploy a Legend!", "VI": "Bàn trống — Triển khai Huyền Thoại!" },
	"synergy_wildcard_tag": { "EN": "(Wildcard)", "VI": "(Vạn Năng)" },
	"rules_bbcode": {
		"EN": "[color=#2EE6D6][b]LEGENDS DUAL-CAST RULES[/b][/color]\n• [color=#FF9E2C][b]HIGH GROUND / VANGUARD[/b][/color]: Deploy on Slab or Path (Vanguards block & drag foes on Shift).\n• [color=#FFF2C2][b]AWAKEN[/b][/color]: Drop duplicate Legend » Lv2 Holo (+35%) » Lv3 Prism (+85%).\n• [color=#2EE6D6][b]SHIFT[/b][/color]: Drop a card on its matching Shift rail (Row ‹› or 2×2 Pivot; VESPERA fits ANY).\n• [color=#FF9E2C][b]OVERCLOCK[/b][/color]: Shift into [b]3 diff Elements[/b] (AETHER = Wildcard) » ×3–6 DMG + Ult.",
		"VI": "[color=#2EE6D6][b]LUẬT CHƠI DUAL-CAST[/b][/color]\n• [color=#FF9E2C][b]HÀNG CAO / TIÊN PHONG[/b][/color]: Đặt trên Bệ Đá hoặc Lối Đi (Tiên Phong ghìm quái & kéo theo khi trượt).\n• [color=#FFF2C2][b]THỨC TỈNH[/b][/color]: Thả thẻ trùng lên nhau » Lv2 Holo (+35%) » Lv3 Prism (+85%).\n• [color=#2EE6D6][b]TRƯỢT BÀN[/b][/color]: Kéo thẻ vào Ray Trượt tương ứng (Ray Hàng ‹› hoặc Xoay 2×2; riêng VESPERA trượt tự do).\n• [color=#FF9E2C][b]QUÁ TẢI ×3–6[/b][/color]: Trượt ghép [b]3 Hệ khác nhau[/b] (AETHER vạn năng) » Tung Tuyệt Kỹ.",
	},
	"controls_bbcode": {
		"EN": "[color=#94A3B8][b]CONTROLS[/b][/color]\n• [b]V[/b]: X-Ray | [b]B[/b]: Binder | [b]H[/b]: Guide\n• [b]Space[/b]: Pause | [b]1-3[/b]: Spd | [b]Z[/b]: Undo",
		"VI": "[color=#94A3B8][b]PHÍM TẮT[/b][/color]\n• [b]V[/b]: X-Ray | [b]B[/b]: Bộ Thẻ | [b]H[/b]: Luật\n• [b]Space[/b]: Dừng | [b]1-3[/b]: Tốc độ | [b]Z[/b]: Hoàn tác",
	},
	"combat_log_hdr": { "EN": "[color=#94A3B8][b]COMBAT LOG[/b][/color]", "VI": "[color=#94A3B8][b]NHẬT KÝ TRẬN ĐẤU[/b][/color]" },

	# --- Combat Log Lines ---
	"log_bastion_ready": { "EN": "[color=#FF9E2C]Bastion ready.[/color] Prep Wave 1 — deploy or shift!", "VI": "[color=#FF9E2C]Thành Lũy sẵn sàng.[/color] Chuẩn bị Đợt 1 — đặt hoặc trượt!" },
	"log_deployed": { "EN": "[color=#FF9E2C]Deployed %s[/color] (Row %d, Col %d)", "VI": "[color=#FF9E2C]Đã triển khai %s[/color] (Hàng %d, Cột %d)" },
	"log_awakened": { "EN": "[color=#FFF2C2]Awakened » Lv%d![/color]", "VI": "[color=#FFF2C2]Thức Tỉnh » Lv%d![/color]" },
	"log_shifted": { "EN": "[color=#2EE6D6]Shifted %s![/color]", "VI": "[color=#2EE6D6]Đã trượt %s![/color]" },
	"log_overclock": { "EN": "[color=#FFF2C2][b]OVERCLOCK ×%.1f![/b][/color]", "VI": "[color=#FFF2C2][b]QUÁ TẢI ×%.1f![/b][/color]" },
	"log_boss_locked": { "EN": "[color=#E63946]ROW %d LOCKED FOR 4s![/color]", "VI": "[color=#E63946]HÀNG %d BỊ KHÓA 4 GIÂY![/color]" },
	"log_wave_start": { "EN": "[color=#FF9E2C][b]Wave %d Launched![/b][/color]", "VI": "[color=#FF9E2C][b]Đợt %d Bắt Đầu![/b][/color]" },
	"log_undid": { "EN": "[color=#94A3B8]Undid last Prep move.[/color]", "VI": "[color=#94A3B8]Đã hoàn tác lượt vừa rồi.[/color]" },
	"log_quick_flip": { "EN": "Shift quick-flip: %s", "VI": "Hướng xoay nhanh: %s" },
	"log_xray_toggle": { "EN": "[color=#2EE6D6]X-Ray Layers:[/color] %s", "VI": "[color=#2EE6D6]Lớp X-Ray:[/color] %s" },
	"log_tut_shift": { "EN": "[color=#2EE6D6]HINT:[/color] Drag a Row ‹› card (or VESPERA) to [b]Row 4 Left Rail[/b] for Overclock ×3!", "VI": "[color=#2EE6D6]GỢI Ý:[/color] Kéo thẻ Ray Hàng ‹› (hoặc VESPERA) vào [b]Ray Trái Hàng 4[/b] để Quá Tải ×3!" },
	"log_spell_row_blast": { "EN": "[color=#FF5A1F]Faultline Flare[/color] hit %d foes!", "VI": "[color=#FF5A1F]Tia Lửa Đứt Gãy[/color] trúng %d quái!" },
	"log_spell_cast": { "EN": "[color=#2EE6D6]Cast:[/color] %s", "VI": "[color=#2EE6D6]Đã tung:[/color] %s" },
	"log_vanguard_drag": { "EN": "[color=#3CE8B5]Vanguard dragged %d pinned foes![/color]", "VI": "[color=#3CE8B5]Tiên Phong kéo theo %d quái![/color]" },
	"log_retreated": { "EN": "[color=#FCA5A5]%s retreated to Discard![/color]", "VI": "[color=#FCA5A5]%s rút lui vào Bài Bỏ![/color]" },
	"log_core_hit": { "EN": "[color=#E63946]Core hit! (-%d HP » %d/%d)[/color]", "VI": "[color=#E63946]Trúng Lõi! (-%d Máu » %d/%d)[/color]" },
	"log_wave_prep_ready": { "EN": "[color=#FF9E2C]Wave %d Prep Ready.[/color]", "VI": "[color=#FF9E2C]Sẵn sàng chuẩn bị Đợt %d.[/color]" },
	"log_endless_start": { "EN": "[color=#2EE6D6][b]ENDLESS OVERDRIVE — WAVE %d![/b][/color]", "VI": "[color=#2EE6D6][b]VÔ TẬN QUÁ TẢI — ĐỢT %d![/b][/color]" },
	"log_r05_proc": { "EN": "[color=#C084FC]Prism Catalyst: +1E & Draw 1![/color]", "VI": "[color=#C084FC]Lăng Kính Xúc Tác: +1 NL & Rút 1![/color]" },
	"log_r05_proc_energy_only": { "EN": "[color=#C084FC]Prism Catalyst: +1E![/color]", "VI": "[color=#C084FC]Lăng Kính Xúc Tác: +1 NL![/color]" },
	"log_r07_proc": { "EN": "[color=#38BDF8]Faultline Magnet hit %d foes (20 True + Slow)![/color]", "VI": "[color=#38BDF8]Nam Châm Đứt Gãy trúng %d quái (20 ST Chuẩn + Chậm)![/color]" },
	"log_spell_overdrive": { "EN": "[color=#2EE6D6]Overdrive Conduit:[/color] Extended %d Overclock(s)!", "VI": "[color=#2EE6D6]Xung Kích Liên Kết:[/color] Kéo dài %d Quá Tải!" },
	"log_spell_detonate": { "EN": "[color=#FF5A1F]Detonate Burn:[/color] Hit %d foes!", "VI": "[color=#FF5A1F]Kích Nổ Thiêu Đốt:[/color] Trúng %d quái!" },
	"log_spell_cool_axes": { "EN": "[color=#6EC1FF]Cool Axes:[/color] All rows cooled!", "VI": "[color=#6EC1FF]Làm Mát Trục:[/color] Đã hạ nhiệt toàn bàn!" },
	"log_spell_cool_axes_e": { "EN": "[color=#6EC1FF]Cool Axes:[/color] All rows cooled (+1E)!", "VI": "[color=#6EC1FF]Làm Mát Trục:[/color] Hạ nhiệt toàn bàn (+1 NL)!" },

	# --- World Banners & Floating Callouts ---
	"call_boss_shattered": { "EN": "ANCHOR BRUTE SHATTERED!", "VI": "ĐÃ HẠ TRÙM MỎ NEO!" },
	"call_overclock_ready": { "EN": "OVERCLOCK ×%.1f READY! (+45%% SHRED)", "VI": "QUÁ TẢI ×%.1f SẴN SÀNG! (+45%% PHÁ GIÁP)" },
	"call_overclock_mult": { "EN": "OVERCLOCK ×%.1f!", "VI": "QUÁ TẢI ×%.1f!" },
	"call_overclock_chain": { "EN": "OVERCLOCK ×%.1f! · CHAIN #%d!", "VI": "QUÁ TẢI ×%.1f! · CHUỖI #%d!" },
	"call_shift_charge": { "EN": "+1 SHIFT CHARGE!", "VI": "+1 LƯỢT TRƯỢT!" },
	"call_cast_prefix": { "EN": "CAST %s", "VI": "DÙNG %s" },
	"call_merge_lv": { "EN": "AWAKEN Lv%d!", "VI": "THỨC TỈNH Lv%d!" },
	"call_rune_suffix": { "EN": "%s RUNE!", "VI": "ẤN %s!" },
	"call_shift_ready_free": { "EN": "SHIFT READY (0E FREE)", "VI": "TRƯỢT SẴN SÀNG (0 NL)" },
	"call_shift_ready_heat": { "EN": "SHIFT READY (+1E HEATED)", "VI": "TRƯỢT SẴN SÀNG (+1 NL NHIỆT)" },
	"call_shift_blocked": { "EN": "× SHIFT BLOCKED: %s", "VI": "× KHÔNG THỂ TRƯỢT: %s" },
	"call_vanguard_drag": { "EN": "DRAGGED %d FOES!", "VI": "KÉO THEO %d QUÁI!" },
	"call_retreated_discard": { "EN": "RETREATED » DISCARD", "VI": "RÚT LUI » BÀI BỎ" },
	"call_core_hp_loss": { "EN": "-%d CORE HP", "VI": "-%d MÁU LÕI" },
	"boss_bar_fmt": { "EN": "BOSS: ANCHOR BRUTE  %d / %d HP  (Locks Row %s @ %s)", "VI": "TRÙM: MỎ NEO  %d / %d MÁU  (Khóa Hàng %s @ %s)" },
	"boss_slam_pill": { "EN": "ANCHOR BRUTE SLAMMING ROW %d (%.1fs)!", "VI": "TRÙM MỎ NEO SẮP KHÓA HÀNG %d (%.1fs)!" },
	"lbl_spawn": { "EN": "SPAWN", "VI": "XUẤT PHÁT" },
	"lbl_core_fmt": { "EN": "CORE %d/%d", "VI": "LÕI %d/%d" },
	"wave_hdr_fmt": { "EN": "WAVE %d: %s", "VI": "ĐỢT %d: %s" },
	"hp_short": { "EN": "HP", "VI": "Máu" },
	"arm_short_fmt": { "EN": " | %d Arm", "VI": " | %d Giáp" },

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
	"binder_tab_legends_fmt": {
		"EN": "LEGENDS (%d/6)",
		"VI": "THẺ HUYỀN THOẠI (%d/6)",
	},
	"binder_tab_milestones_fmt": {
		"EN": "MILESTONES & RECORDS (%d/10)",
		"VI": "THÀNH TỰU & KỶ LỤC (%d/10)",
	},
	"career_summary_fmt": {
		"EN": "Runs: %d  |  Wins: %d  |  Best Score: %d  |  Highest Wave: %d  |  Top Hazard: %s",
		"VI": "Ván chơi: %d  |  Chiến thắng: %d  |  Điểm cao nhất: %d  |  Đợt cao nhất: %d  |  Hiểm Họa cao nhất: %s",
	},
	"career_haz_none": { "EN": "—", "VI": "—" },
	"milestone_unlocked_toast": {
		"EN": "MILESTONE UNLOCKED: %s",
		"VI": "THÀNH TỰU MỚI: %s",
	},
	"toast_row_locked": {
		"EN": "ROW %d LOCKED!",
		"VI": "KHÓA HÀNG %d!",
	},
	"milestone_state_unlocked": { "EN": "UNLOCKED", "VI": "ĐÃ MỞ" },
	"milestone_state_locked": { "EN": "LOCKED", "VI": "CHƯA MỞ" },
	"seed_fmt": { "EN": "SEED #%d", "VI": "SEED #%d" },
	"M01_FIRST_OVERCLOCK_name": { "EN": "First Faultline", "VI": "Đứt Gãy Đầu Tiên" },
	"M01_FIRST_OVERCLOCK_desc": { "EN": "Trigger your first Faultline Overclock.", "VI": "Kích hoạt Quá Tải Đứt Gãy đầu tiên." },
	"M02_AWAKENED_SSR_name": { "EN": "Prismatic Awakening", "VI": "Thức Tỉnh Cầu Vồng" },
	"M02_AWAKENED_SSR_desc": { "EN": "Awaken any Legend to Lv3 Prismatic.", "VI": "Thức tỉnh Huyền Thoại lên Lv3 Prism." },
	"M03_VANGUARD_TACTICIAN_name": { "EN": "Vanguard Tactician", "VI": "Bậc Thầy Tiên Phong" },
	"M03_VANGUARD_TACTICIAN_desc": { "EN": "Drag 5+ foes on shifted slabs in one run.", "VI": "Kéo 5+ quái bằng trượt bàn trong 1 ván." },
	"M04_BOSS_SLAYER_name": { "EN": "Anchor Breaker", "VI": "Phá Vỡ Mỏ Neo" },
	"M04_BOSS_SLAYER_desc": { "EN": "Defeat the Wave 5 Anchor Brute Boss.", "VI": "Hạ gục Trùm Mỏ Neo ở Đợt 5." },
	"M05_GILDED_HEIRLOOM_name": { "EN": "Gilded Heirloom", "VI": "Di Sản Hoàng Kim" },
	"M05_GILDED_HEIRLOOM_desc": { "EN": "Engrave a permanent 24K Gold Heirloom.", "VI": "Khắc vĩnh viễn 1 Thẻ Di Sản Vàng 24K." },
	"M06_UNTOUCHED_BASTION_name": { "EN": "Untouched Bastion", "VI": "Thành Lũy Bất Bại" },
	"M06_UNTOUCHED_BASTION_desc": { "EN": "Win with full Core HP.", "VI": "Chiến thắng với Máu Lõi nguyên vẹn." },
	"M07_HAZARD_CONQUEROR_name": { "EN": "Hazard Conqueror", "VI": "Chinh Phục Hiểm Họa" },
	"M07_HAZARD_CONQUEROR_desc": { "EN": "Win on Hazard II or higher.", "VI": "Chiến thắng ở Hiểm Họa II trở lên." },
	"M08_APEX_ARCHITECT_name": { "EN": "Apex Architect", "VI": "Kiến Trúc Sư Đỉnh Cao" },
	"M08_APEX_ARCHITECT_desc": { "EN": "Win on Hazard III.", "VI": "Chiến thắng ở cấp Hiểm Họa III." },
	"M09_ENDLESS_VOYAGER_name": { "EN": "Endless Voyager", "VI": "Lữ Khách Vô Tận" },
	"M09_ENDLESS_VOYAGER_desc": { "EN": "Reach Wave 8+ in Endless Overdrive.", "VI": "Đạt Đợt 8+ trong chế độ Vô Tận." },
	"M10_GRAND_COLLECTOR_name": { "EN": "Grand Collector", "VI": "Nhà Sưu Tập Đại Tài" },
	"M10_GRAND_COLLECTOR_desc": { "EN": "Own all 6 Legends and unlock 3+ SSR Prism or 24K Gold finishes.", "VI": "Sở hữu đủ 6 Huyền Thoại và mở 3+ hạng SSR Cầu Vồng hoặc Vàng 24K." },
	"hotkeys_guide_hdr": {
		"EN": "KEYBOARD SHORTCUTS & STEAM DECK CONTROLS",
		"VI": "PHÍM TẮT ĐIỀU KHIỂN & STEAM DECK",
	},
	"hotkeys_guide_body": {
		"EN": "Space: Start Wave / Pause  •  1–3: Speed  •  Tab: Cycle Legend  •  Q/E: Targeting  •  R: Recall (or Flip)  •  M: Mulligan  •  Z: Undo  •  V: X-Ray  •  B: Binder  •  H: Guide  •  Esc: Cancel/Menu",
		"VI": "Space: Bắt đầu / Dừng  •  1–3: Tốc độ  •  Tab: Đổi Huyền Thoại  •  Q/E: Mục tiêu  •  R: Thu hồi (hoặc Đảo hướng)  •  M: Đổi bài  •  Z: Hoàn tác  •  V: X-Ray  •  B: Bộ thẻ  •  H: Luật  •  Esc: Hủy/Menu",
	},
	"binder_sub": {
		"EN": "Click any Legend to inspect its 360° 3D Holo card & preview all 5 collector finishes!",
		"VI": "Chạm bất kỳ Huyền Thoại nào để xoay ngắm 360° hiệu ứng Holo 3D & đổi 5 hạng bề mặt!",
	},
	"binder_back": { "EN": "CLOSE BINDER", "VI": "ĐÓNG BỘ SƯU TẬP" },
	"binder_locked_fmt": { "EN": "LOCKED %s", "VI": "KHÓA %s" },
	"insp_hint": {
		"EN": "Move cursor across the card to tilt 3D depth & foil light. Switch finishes or flip to view the card back!",
		"VI": "Di chuột lên thẻ để nghiêng ánh sáng 3D. Đổi 5 hạng bề mặt hoặc lật mặt sau thẻ!",
	},
	"insp_deploy_lbl": { "EN": "DEPLOY / AWAKEN:", "VI": "TRIỂN KHAI / THỨC TỈNH:" },
	"insp_shift_lbl": { "EN": "SHIFT:", "VI": "TRƯỢT:" },
	"insp_ult_lbl": { "EN": "OVERCLOCK ULTIMATE (%s):", "VI": "TUYỆT KỸ QUÁ TẢI (%s):" },
	"insp_conduit_lbl": { "EN": "CONDUIT:", "VI": "LIÊN KẾT:" },
	"insp_heirloom_lbl": { "EN": "24K HEIRLOOM:", "VI": "DI SẢN 24K:" },
	"insp_cost_fmt": { "EN": "Cost %dE", "VI": "Phí %d NL" },
	"insp_stats_fmt": { "EN": "• [b]ATK:[/b] %d   |   [b]DEF:[/b] %d   |   [b]BLOCK:[/b] %d   |   [b]RANGE:[/b] %.2f", "VI": "• [b]CÔNG:[/b] %d   |   [b]THỦ:[/b] %d   |   [b]CHẶN:[/b] %d   |   [b]TẦM:[/b] %.2f" },
	"insp_default_hdr": {
		"EN": "[color=#FF9E2C][b]TACTICAL INSPECTOR[/b][/color]\nHover any [b]Legend Card[/b], [b]Unit[/b], or [b]Slab[/b] for stats.\nPress [color=#2EE6D6][b]V[/b][/color] (X-Ray) • [color=#E0AAFF][b]B[/b][/color] (Binder) • [color=#FF9E2C][b]H[/b][/color] (Guide)\n\n",
		"VI": "[color=#FF9E2C][b]KÍNH SOI CHIẾN THUẬT[/b][/color]\nDi chuột lên [b]Thẻ Bài[/b], [b]Nhân Vật[/b] hoặc [b]Ô Đá[/b].\nNhấn [color=#2EE6D6][b]V[/b][/color] (X-Ray) • [color=#E0AAFF][b]B[/b][/color] (Bộ Thẻ) • [color=#FF9E2C][b]H[/b][/color] (Luật)\n\n",
	},
	"insp_cell_spawn": { "EN": "SPAWN RIFT", "VI": "CỔNG QUÁI" },
	"insp_cell_core": { "EN": "CORE CITADEL", "VI": "LÕI THÀNH LŨY" },
	"insp_cell_anchor": { "EN": "ANCHOR KEYSTONE", "VI": "TRỤ NEO CỐ ĐỊNH" },
	"insp_cell_foundation": { "EN": "FOUNDATION SLAB", "VI": "BỆ ĐÁ CAO" },
	"insp_cell_path": { "EN": "PATH SLAB", "VI": "LỐI ĐI ĐÁ" },
	"insp_rune_oil": { "EN": "OIL (+35% PYRO)", "VI": "DẦU (+35% HỎA)" },
	"insp_rune_haste": { "EN": "HASTE (+28% Spd)", "VI": "GIA TỐC (+28% Tốc)" },
	"insp_rune_none": { "EN": "None", "VI": "Không" },
	"insp_heat_cool": { "EN": "COOL (0E)", "VI": "NGUỘI (0 NL)" },
	"insp_heat_hot": { "EN": "HEATED (+1E)", "VI": "NÓNG (+1 NL)" },
	"insp_heat_over": { "EN": "OVERHEATED (LOCKED)", "VI": "QUÁ NHIỆT (KHÓA)" },
	"insp_cell_body": {
		"EN": "[color=#2EE6D6][b]%s (%d, %d)[/b][/color]\n• Slab Rune: [b]%s[/b]\n• Row %d Thermal State: [b]%s[/b]\n\n",
		"VI": "[color=#2EE6D6][b]%s (%d, %d)[/b][/color]\n• Ấn Ô Đá: [b]%s[/b]\n• Nhiệt Hàng %d: [b]%s[/b]\n\n",
	},
	"insp_tower_body": {
		"EN": "[color=%s][b]%s (Lv%d)[/b][/color]  ·  %s\n%s• Base DMG: [b]%.1f[/b] | Rate: [b]%.2f/s[/b] | Range: [b]%.1f[/b]\n• Active Conduits: [color=#2EE6D6][b]%d[/b][/color] (+%d%% DMG)\n• Lifetime DMG: [b]%d[/b]\n\n[color=#FFD599]%s[/color]\n[color=#7BF5EA]Conduit: %s[/color]",
		"VI": "[color=%s][b]%s (Lv%d)[/b][/color]  ·  %s\n%s• ST Cơ Bản: [b]%.1f[/b] | Tốc: [b]%.2f/s[/b] | Tầm: [b]%.1f[/b]\n• Liên Kết: [color=#2EE6D6][b]%d[/b][/color] (+%d%% ST)\n• Tổng ST: [b]%d[/b]\n\n[color=#FFD599]%s[/color]\n[color=#7BF5EA]Liên Kết: %s[/color]",
	},
	"btn_flip_card": { "EN": "FLIP FRONT / BACK", "VI": "LẬT MẶT TRƯỚC / SAU" },
	"btn_back_binder": { "EN": "‹ BACK TO BINDER", "VI": "‹ QUAY LẠI BỘ SƯU TẬP" },
	"finish_0": { "EN": "Lv1 PBR", "VI": "Lv1 PBR" },
	"finish_1": { "EN": "SAR Etch", "VI": "Vân Lụa SAR" },
	"finish_2": { "EN": "Cosmos", "VI": "Holo Sao" },
	"finish_3": { "EN": "SSR Prism", "VI": "SSR Cầu Vồng" },
	"finish_4": { "EN": "24K Gold", "VI": "Vàng 24K" },

	# --- Relic & End Screen + Heirloom Engraving ---
	"relic_title": { "EN": "TECTONIC RELIC VAULT — CHOOSE 1 RELIC", "VI": "KHO DI VẬT ĐỊA CHẤN — CHỌN 1 DI VẬT" },
	"relic_sub": { "EN": "Draft 1 synergistic Relic to break armored shield walls & amplify Overclock!", "VI": "Chọn 1 Di Vật cộng hưởng để phá tường giáp & khuếch đại Quá Tải!" },
	"btn_equip_relic": { "EN": "EQUIP RELIC", "VI": "TRANG BỊ DI VẬT" },
	"btn_continue_endless": { "EN": "CONTINUE ENDLESS (W6+)", "VI": "TIẾP TỤC VÔ TẬN (ĐỢT 6+)" },
	"victory_title": { "EN": "CITADEL SECURED — VICTORY!", "VI": "BẢO VỆ THÀNH LŨY — CHIẾN THẮNG!" },
	"defeat_title": { "EN": "CORE BREACHED — DEFEAT", "VI": "LÕI BỊ PHÁ VỠ — THẤT BẠI" },
	"haz_lbl": { "EN": "HAZARD:", "VI": "HIỂM HỌA:" },
	"haz_0": { "EN": "Std", "VI": "Chuẩn" },
	"haz_1": { "EN": "I", "VI": "I" },
	"haz_2": { "EN": "II", "VI": "II" },
	"haz_3": { "EN": "III", "VI": "III" },
	"haz_badge_fmt": { "EN": "H%d", "VI": "H%d" },
	"haz_tip_0": { "EN": "Standard (1.0x HP, +0 Arm, 15 Core HP)", "VI": "Chuẩn (1.0x Máu, +0 Giáp, 15 Máu Lõi)" },
	"haz_tip_1": { "EN": "Hazard I (1.18x HP, +4 Arm, 15 HP, x1.25 Score)", "VI": "Hiểm Họa I (1.18x Máu, +4 Giáp, 15 HP, x1.25 Điểm)" },
	"haz_tip_2": { "EN": "Hazard II (1.35x HP, +7 Arm, 12 HP, x1.60 Score)", "VI": "Hiểm Họa II (1.35x Máu, +7 Giáp, 12 HP, x1.60 Điểm)" },
	"haz_tip_3": { "EN": "Hazard III (1.55x HP, +10 Arm, 10 HP, Dual Slam, x2.1 Score)", "VI": "Hiểm Họa III (1.55x Máu, +10 Giáp, 10 HP, Đập Kép, x2.1 Điểm)" },
	"summary_score": { "EN": "Score", "VI": "Điểm" },
	"summary_hazard": { "EN": "Hazard", "VI": "Cấp Độ" },
	"wave_endless_fmt": { "EN": "Endless %d", "VI": "Vô Tận %d" },
	"endless_wave_title_fmt": { "EN": "Endless Overdrive %d", "VI": "Vô Tận Quá Tải %d" },
	"endless_wave_summary_fmt": { "EN": "Escalating Aegis Phalanx & Rift Stalkers", "VI": "Đội hình Khiên Aegis & Kẻ Rình Đứt Gãy tăng cấp" },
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
	"btn_copy_json": { "EN": "COPY REPORT", "VI": "SAO CHÉP BÁO CÁO" },
	"summary_hdr": { "EN": "CAMPAIGN SUMMARY", "VI": "TỔNG KẾT CHIẾN DỊCH" },
	"summary_core": { "EN": "Core HP", "VI": "Máu Lõi" },
	"summary_wave": { "EN": "Wave", "VI": "Đợt" },
	"summary_kills": { "EN": "Kills", "VI": "Hạ Gục" },
	"summary_deploys": { "EN": "Deploys: [b]%d[/b] (%d Awaken)", "VI": "Triển Khai: [b]%d[/b] (%d Thức Tỉnh)" },
	"summary_shifts": { "EN": "Shifts: [b]%d[/b] ([color=#2EE6D6][b]%.1f%%[/b][/color])", "VI": "Trượt Bàn: [b]%d[/b] ([color=#2EE6D6][b]%.1f%%[/b][/color])" },
	"summary_overclocks": { "EN": "Overclocks", "VI": "Quá Tải" },
	"summary_blocks": { "EN": "Blocks", "VI": "Chặn Quái" },
	"summary_drags": { "EN": "Dragged Foes", "VI": "Kéo Quái" },
	"summary_time": { "EN": "Time", "VI": "Thời Gian" },
	"heirloom_badge_short": { "EN": "24K HEIRLOOM", "VI": "DI SẢN 24K" },
	"dmg_fmt_k": { "EN": "%s · %.1fk DMG", "VI": "%s · %.1fk ST" },

	# --- Card Badges & Slot Tags ---
	"slot_high": { "EN": "HIGH", "VI": "CAO" },
	"slot_path": { "EN": "PATH", "VI": "ĐƯỜNG" },
	"mode_deploy": { "EN": "DEPLOY", "VI": "TRIỂN KHAI" },
	"mode_awaken": { "EN": "AWAKEN", "VI": "THỨC TỈNH" },
	"mode_shift": { "EN": "SHIFT", "VI": "TRƯỢT" },
	"vec_row": { "EN": "ROW", "VI": "HÀNG" },
	"vec_pivot": { "EN": "2×2", "VI": "2×2" },
	"vec_any": { "EN": "ANY", "VI": "TỰ DO" },
	"cutin_sub": { "EN": "FAULTLINE OVERCLOCK ULTIMATE", "VI": "TUYỆT KỸ QUÁ TẢI ĐỨT GÃY" },

	# --- Targeting & Recall ---
	"tgt_first": { "EN": "First", "VI": "Đầu tiên" },
	"tgt_strongest": { "EN": "Strongest", "VI": "Mạnh nhất" },
	"tgt_weakest": { "EN": "Weakest", "VI": "Yếu nhất" },
	"tgt_closest": { "EN": "Closest", "VI": "Gần nhất" },
	"btn_targeting": { "EN": "Target: %s", "VI": "Mục tiêu: %s" },
	"btn_recall_prep": { "EN": "Recall (+%dE)", "VI": "Thu hồi (+%d NL)" },
	"btn_recall_combat": { "EN": "Recall (+15G)", "VI": "Thu hồi (+15V)" },
	"btn_recall_garrison": { "EN": "Garrison (Fixed)", "VI": "Đồn Trú (Cố định)" },
	"tip_recall_garrison": {
		"EN": "Starter garrison unit — slide its stone slab to reposition",
		"VI": "Đơn vị đồn trú khởi đầu — hãy trượt khối đá để dịch chuyển",
	},
	"toast_recalled": { "EN": "%s recalled (%s · %s)", "VI": "Đã thu hồi %s (%s · %s)" },
	"toast_recalled_e": { "EN": "+%dE", "VI": "+%d NL" },
	"toast_recalled_g": { "EN": "+%dG", "VI": "+%dV" },
	"toast_recalled_hand": { "EN": "Hand", "VI": "Tay bài" },
	"toast_recalled_discard": { "EN": "Discard", "VI": "Bài bỏ" },
	"toast_targeting_changed": { "EN": "%s » Target: %s", "VI": "%s » Mục tiêu: %s" },

	# --- Prep Mulligan ---
	"btn_mulligan": { "EN": "Mulligan 1×", "VI": "Đổi Bài 1×" },
	"btn_mulligan_used": { "EN": "Mulligan Used", "VI": "Đã Đổi Bài" },
	"toast_mulligan": { "EN": "Redrew %d fresh cards!", "VI": "Đã xáo lại %d lá bài mới!" },

	# --- Next-Wave Preview & Boss Telegraph ---
	"next_wave_hdr": { "EN": "NEXT · W%d", "VI": "ĐỢT KẾ · Đ%d" },
	"next_wave_final": { "EN": "FINAL WAVE · ALL OUT", "VI": "ĐỢT CUỐI · DỐC TOÀN LỰC" },
	"boss_telegraph_warn": {
		"EN": "WARNING! BOSS LOCKING ROW %d — SHIFT NOW!",
		"VI": "CẢNH BÁO! BOSS SẮP KHÓA HÀNG %d — TRƯỢT NGAY!",
	},
	"enemy_crawler": { "EN": "Crawler", "VI": "Bọ Đá" },
	"enemy_sprinter": { "EN": "Sprinter", "VI": "Tốc Hỏa" },
	"enemy_golem": { "EN": "Golem", "VI": "Khôi Lỗi" },
	"enemy_anchor_brute": { "EN": "Anchor Brute", "VI": "Trùm Mỏ Neo" },
	"enemy_aegis_weaver": { "EN": "Aegis Weaver", "VI": "Kẻ Dệt Khiên" },
	"enemy_rift_stalker": { "EN": "Rift Stalker", "VI": "Kẻ Rình Đứt Gãy" },

	# --- Pause / Settings Accessibility & Audio ---
	"lbl_settings_hdr": { "EN": "AUDIO & ACCESSIBILITY", "VI": "ÂM THANH & HỖ TRỢ" },
	"lbl_bgm_vol": { "EN": "Music Volume", "VI": "Nhạc Nền" },
	"lbl_sfx_vol": { "EN": "SFX Volume", "VI": "Âm Thanh SFX" },
	"lbl_shake_strength": { "EN": "Screen Shake", "VI": "Độ Rung" },
	"lbl_reduce_flash": { "EN": "Reduce Flash", "VI": "Giảm Chớp" },
	"lbl_reduce_motion": { "EN": "Reduce Motion", "VI": "Giảm Chuyển Cam" },
	"htp_title": {
		"EN": "HOW TO PLAY SHIFTWARD — LEGENDS OF THE FAULTLINE",
		"VI": "HƯỚNG DẪN CHƠI SHIFTWARD — HUYỀN THOẠI ĐỨT GÃY",
	},
	"htp_p1_title": { "EN": "1. HIGH GROUND & VANGUARD", "VI": "1. HÀNG CAO & TIÊN PHONG" },
	"htp_p1_body": {
		"EN": "Deploy Vanguard Legends (KAZURA, ROSALYN) on the enemy lane to block 2 foes, or High Ground Legends on Foundation Slabs. Drop duplicates to Awaken Lv2 » Lv3 SSR Prism.",
		"VI": "Đặt Tiên Phong (KAZURA, ROSALYN) trên lối đi để ghìm 2 quái, hoặc Xạ Thủ/Pháp Sư Hàng Cao trên Bệ Đá. Thả thẻ trùng để Thức Tỉnh Lv2 » Lv3 SSR Prism.",
	},
	"htp_p2_title": { "EN": "2. TECTONIC SHIFT & DRAG", "VI": "2. TRƯỢT BÀN ĐÁ & KÉO QUÁI" },
	"htp_p2_body": {
		"EN": "Drop a card onto its matching Shift rail (Row ‹› or 2×2 Pivot; VESPERA fits ANY) mid-wave. Sliding slabs drag pinned foes alongside your Vanguards into Overclock killzones.",
		"VI": "Kéo thẻ vào Ray Trượt tương ứng (Ray Hàng ‹› hoặc Xoay 2×2; riêng VESPERA trượt tự do) ngay giữa trận. Khi hàng đá trượt, Tiên Phong kéo theo nhóm quái đang ghìm vào vùng Quá Tải.",
	},
	"htp_p3_title": { "EN": "3. OVERCLOCK ×3–6 & 24K HEIRLOOM", "VI": "3. QUÁ TẢI ×3–6 & DI SẢN 24K" },
	"htp_p3_body": {
		"EN": "Shift 3 different Elements into a Line or L-Triad (AETHER VESPERA = Wildcard) for Overclock ×3.0–6.0 and Ultimate Cut-In. Clear Wave 5 to engrave a 24K Gold Heirloom.",
		"VI": "Trượt ghép cụm 3 Huyền Thoại khác Hệ (AETHER VESPERA là hệ vạn năng) để kích Quá Tải ×3.0–6.0 và Cut-In Tuyệt Kỹ. Thắng Đợt 5 để khắc vĩnh viễn Thẻ Di Sản Vàng 24K.",
	},
	"htp_back": { "EN": "GOT IT — BACK", "VI": "ĐÃ HIỂU — QUAY LẠI" },
	"insp_compare_2d3d": { "EN": "2D|3D COMPARE", "VI": "SO SÁNH 2D|3D" },
	"insp_mode_prefix": { "EN": "MODE: ", "VI": "XEM: " },
	"opt_off": { "EN": "OFF", "VI": "Tắt" },
	"opt_half": { "EN": "50%", "VI": "50%" },
	"opt_full": { "EN": "100%", "VI": "100%" },
	"opt_on": { "EN": "ON", "VI": "Bật" },
	"card_buff_pill_fmt": { "EN": "+%d ATK / +%d DEF", "VI": "+%d CÔNG / +%d THỦ" },
	"heirloom_mark_fmt": { "EN": "WIN#%02d · %s DMG", "VI": "THẮNG#%02d · %s ST" },
	"awaken_arrow_lbl": { "EN": "AWAKEN » LV UP!", "VI": "THỨC TỈNH » LÊN CẤP!" },
	"rune_oil_short": { "EN": "OIL", "VI": "DẦU" },
	"rune_haste_short": { "EN": "HASTE", "VI": "GIA TỐC" },
	"dir_right_lbl": { "EN": "RIGHT ›", "VI": "TRƯỢT PHẢI ›" },
	"dir_left_lbl": { "EN": "‹ LEFT", "VI": "‹ TRƯỢT TRÁI" },
	"boss_tag_suffix": { "EN": " · BOSS", "VI": " · TRÙM" },
	"mode_clay_sculpt": { "EN": "CLAY SCULPT", "VI": "ĐIÊU KHẮC ĐẤT SÉT" },
	"insp_energy_unit": { "EN": "%dE", "VI": "%d NL" },
	"insp_card_mode_spell": { "EN": "SPELL", "VI": "PHÉP THUẬT" },
	"insp_card_mode_rune": { "EN": "SLAB RUNE", "VI": "ẤN Ô ĐÁ" },
	"role_high": { "EN": "HIGH GROUND", "VI": "HÀNG CAO" },
	"role_vanguard": { "EN": "VANGUARD", "VI": "TIÊN PHONG" },
	"card_stat_fmt": { "EN": "ATK %d · DEF %d", "VI": "CÔNG %d · THỦ %d" },
	"card_stat_block_fmt": { "EN": "ATK %d · DEF %d · BLK %d", "VI": "CÔNG %d · THỦ %d · CHẶN %d" },
	"C05_micro": { "EN": "30 Row DMG · +1 Draw", "VI": "30 ST Hàng · +1 Thẻ" },
	"C06_micro": { "EN": "+1 Shift · +1 Energy", "VI": "+1 Trượt · +1 NL" },
	"C07_micro": { "EN": "+2.5s Overclock · 24 DMG", "VI": "+2.5s QT · 24 ST" },
	"C08_micro": { "EN": "Draw 2 · +1 Energy", "VI": "Rút 2 Thẻ · +1 NL" },
	"C09_micro": { "EN": "Oil: -20% Spd · +35% Pyro", "VI": "Dầu: -20% Tốc · +35% Hỏa" },
	"C10_micro": { "EN": "Haste: +28% Atk Spd", "VI": "Gia Tốc: +28% Tốc Đánh" },
}

const SEAL_SHORT: Dictionary = {
	"SWIFT":      { "EN": "SWIFT",      "VI": "THẦN TỐC" },
	"VOLTAIC":    { "EN": "VOLTAIC",    "VI": "LÔI ĐIỆN" },
	"COOLING":    { "EN": "COOLING",    "VI": "LÀM MÁT" },
	"RESONANT":   { "EN": "RESONANT",   "VI": "CỘNG HƯỞNG" },
	"BULWARK":    { "EN": "BULWARK",    "VI": "THÀNH LŨY" },
	"BLOODFORGE": { "EN": "BLOODFORGE", "VI": "HUYẾT RÈN" },
}

const SEAL_DESC: Dictionary = {
	"SWIFT":      { "EN": "SWIFT (-1 Energy Cost)", "VI": "THẦN TỐC (-1 NL)" },
	"VOLTAIC":    { "EN": "VOLTAIC (+1 Chain Bounce)", "VI": "LÔI ĐIỆN (+1 Sét Lan)" },
	"COOLING":    { "EN": "COOLING (Free Heat Shift)", "VI": "LÀM MÁT (0 Nhiệt)" },
	"RESONANT":   { "EN": "RESONANT (+1s Overclock)", "VI": "CỘNG HƯỞNG (+1s QT)" },
	"BULWARK":    { "EN": "BULWARK (+1 Block, +25% DEF)", "VI": "THÀNH LŨY (+1 Chặn, +25% Thủ)" },
	"BLOODFORGE": { "EN": "BLOODFORGE (+20% ATK)", "VI": "HUYẾT RÈN (+20% Công)" },
}

const REASON_STRINGS: Dictionary = {
	"NO_SHIFT_CHARGES":     { "EN": "No Shift Charges", "VI": "Hết Lượt Trượt" },
	"NOT_ENOUGH_ENERGY":    { "EN": "Not Enough Energy", "VI": "Thiếu Năng Lượng" },
	"LOW_ENERGY":           { "EN": "Not Enough Energy", "VI": "Thiếu Năng Lượng" },
	"HEATED_NEED_1_ENERGY": { "EN": "Heated: Need +1E", "VI": "Trục Nóng: Cần +1 NL" },
	"NEED_FOUNDATION":      { "EN": "Needs High Ground Slab", "VI": "Cần Ô Bệ Đá Cao" },
	"NEED_PATH":            { "EN": "Needs Lane Path Slab", "VI": "Cần Ô Lối Đi" },
	"NEED_PATH_SLAB":       { "EN": "Needs Lane Path Slab", "VI": "Cần Ô Lối Đi" },
	"AXIS_OVERHEATED":      { "EN": "Axis Overheated (Locked)", "VI": "Trục Quá Nhiệt (Khóa)" },
	"OVERHEATED_LOCKED":    { "EN": "Axis Overheated (Locked)", "VI": "Trục Quá Nhiệt (Khóa)" },
	"ANCHOR_LOCKED":        { "EN": "Anchor Pillar Locked", "VI": "Trụ Neo Cố Định" },
	"PATH_BLOCKED":         { "EN": "Path Would Be Blocked", "VI": "Bị Chặn Đường Đi" },
	"VECTOR_MISMATCH":      { "EN": "Shift Rail Mismatch", "VI": "Sai Ray Trượt Của Thẻ" },
	"WRONG_SHIFT_VECTOR":   { "EN": "Shift Rail Mismatch", "VI": "Sai Ray Trượt Của Thẻ" },
	"ROW_LOCKED":           { "EN": "Row Locked by Boss", "VI": "Hàng Bị Trùm Khóa" },
	"SLAB_LOCKED":          { "EN": "Slab Temporarily Locked", "VI": "Ô Đá Đang Bị Khóa" },
	"OCCUPIED":             { "EN": "Slab Occupied", "VI": "Ô Đá Đã Có Quân" },
	"WRONG_SLAB_TYPE":      { "EN": "Wrong Slab Type", "VI": "Sai Loại Ô Đá" },
	"GARRISON_LOCKED":      { "EN": "Garrison Unit (Fixed)", "VI": "Quân Đồn Trú (Cố Định)" },
	"CARD_NOT_IN_HAND":     { "EN": "Card Not in Hand", "VI": "Thẻ Không Trên Tay" },
	"WRONG_PHASE":          { "EN": "Unavailable Now", "VI": "Không Thể Dùng Lúc Này" },
	"OUT_OF_BOUNDS":        { "EN": "Out of Bounds", "VI": "Ngoài Bàn Cờ" },
	"INVALID_TOWER":        { "EN": "Invalid Unit", "VI": "Đơn Vị Không Hợp Lệ" },
	"BLOCKED":              { "EN": "Blocked", "VI": "Bị Chặn" },
	"INVALID":              { "EN": "Invalid Move", "VI": "Nước Đi Không Hợp Lệ" },
}

const WAVE_VI: Dictionary = {
	"1": { "title": "Đợt Đột Phá Đầu", "summary": "10 Bọ Đá — Làm quen Triển Khai & Trượt Địa Chấn" },
	"2": { "title": "Phục Kích Đứt Gãy", "summary": "10 Bọ Đá + 7 Tốc Hỏa + 3 Kẻ Rình Đứt Gãy — Làm chậm hoặc Ghìm!" },
	"3": { "title": "Tường Khiên Aegis", "summary": "4 Khôi Lỗi + 1 Kẻ Dệt Khiên (+18 Giáp!) + 6 Tốc Hỏa — Phá giáp!" },
	"4": { "title": "Đứt Gãy Công Thành", "summary": "5 Khôi Lỗi + 2 Dệt Khiên + 4 Rình Đứt Gãy + 11 Tốc Hỏa!" },
	"5": { "title": "TRÙM: Mỏ Neo Khổng Lồ", "summary": "5 Khôi Lỗi + 2 Dệt Khiên + 7 Rình Đứt Gãy + TRÙM (Khóa hàng!)" },
}

const RELIC_VI: Dictionary = {
	"R01": {
		"name": "Mỡ Địa Chấn",
		"short": "+1 Trượt",
		"desc": "Bắt đầu mỗi đợt với +1 Lượt Trượt (2 » 3).",
	},
	"R02": {
		"name": "Tụ Hổ Phách",
		"short": "+24 Xung",
		"desc": "Mỗi lần Quá Tải phát xung +24 ST lên quái quanh đó & thưởng +6 Vàng.",
	},
	"R03": {
		"name": "Đá Cộng Hưởng",
		"short": "+25% LK",
		"desc": "Hiệu ứng Liên Kết tăng từ +15% lên +25% ST cho mỗi Huyền Thoại khác Hệ đứng cạnh.",
	},
	"R04": {
		"name": "Huy Hiệu Tiên Phong",
		"short": "+1 Chặn/Hồi",
		"desc": "Tất cả Tiên Phong nhận +1 Chặn & hồi 25% Máu tối đa khi ô đá trượt!",
	},
	"R05": {
		"name": "Lăng Kính Xúc Tác",
		"short": "QT +1NL/Rút",
		"desc": "Lần Quá Tải đầu tiên mỗi đợt tặng +1 Năng Lượng & rút 1 thẻ!",
	},
	"R06": {
		"name": "Đe Hắc Diện",
		"short": "Lv2+ Chí Mạng",
		"desc": "Huyền Thoại Thức Tỉnh Lv2/Lv3 nhận 25% tỉ lệ Chí Mạng (x1.75 ST)!",
	},
	"R07": {
		"name": "Nam Châm Đứt Gãy",
		"short": "Trượt 20 Chuẩn",
		"desc": "Trượt ô đá làm dịch chuyển/kéo quái gây 20 ST Chuẩn & Làm Chậm 1.6s!",
	},
	"R08": {
		"name": "Sổ Vàng Hoàng Kim",
		"short": "+15%V / +Công",
		"desc": "+15% Vàng khi hạ quái (tối thiểu +1) & mỗi 80 Vàng giữ tăng +8% Công (tối đa +40%)!",
	},
}

const LEGEND_VI: Dictionary = {
	"L01": {
		"title": "Huyết Long Kiếm Vũ",
		"build": "Tiên Phong: Chặn 2 quái, chém lan +4 Thiêu Đốt & đốt hàng Quá Nhiệt.",
		"shift": "Trượt Hàng (+14 ST & +3 Thiêu Đốt toàn hàng).",
		"ult": "BÙNG NỔ HỎA LONG",
		"desc": "Chặn 2 quái trên lối đi & kéo theo khi trượt bàn. Chém lan lửa rồng (+4 Thiêu Đốt). Tuyệt kỹ: Kích nổ toàn bộ Thiêu Đốt trong tầm.",
		"conduit": "+3 Thiêu Đốt & +15% ST cho đồng đội cạnh; hàng Nóng thiêu đốt kẻ địch.",
	},
	"L02": {
		"title": "Hắc Long Vương Hậu",
		"build": "Hàng Cao: Sét chuỗi vực thẳm (+3 mục tiêu, mạnh hơn với quái Chậm).",
		"shift": "Trượt Hàng (Gây Sốc Điện 2.8s toàn hàng).",
		"ult": "HÀNG RÀO LÔI ĐIỆN",
		"desc": "Sét chuỗi vực thẳm nảy +3 mục tiêu (thêm sát thương lên quái Chậm). Tuyệt kỹ: Nối hàng rào sét giữa Tam Hệ & gây Sốc Điện 2.5s.",
		"conduit": "+1 Sét Lan & +15% ST cho Huyền Thoại đứng cạnh.",
	},
	"L03": {
		"title": "Ngọc Long Xạ Thủ",
		"build": "Hàng Cao: Súng song nòng phá -4.5 Giáp mỗi phát (âm tới -35 Giáp!).",
		"shift": "Trượt Hàng (Phá -8 Giáp quái dọc hàng).",
		"ult": "ĐẠI HỒNG THỦY AXIT",
		"desc": "Xạ kích ray ngọc kép bào giáp xuống dưới 0. Tuyệt kỹ: Đại Hồng Thủy Axit bào -12 Giáp diện rộng & nổ Ăn Mòn.",
		"conduit": "Phá -4.5 Giáp mỗi đòn (âm tới -35 Giáp = +52.5% ST!).",
	},
	"L04": {
		"title": "Thanh Long Kiếm Sư",
		"build": "Hàng Cao: Phi kiếm băng diện rộng (Làm Chậm 35%). Tuyệt kỹ Đóng Băng.",
		"shift": "Xoay 2×2 90° (Làm Chậm quái lân cận 2.8s).",
		"ult": "BĂNG PHONG TUYỆT ĐỐI",
		"desc": "Mưa phi kiếm băng diện rộng gây Làm Chậm 35%. Tuyệt kỹ: Đóng băng toàn bộ kẻ địch trong tầm 1.0s–1.45s.",
		"conduit": "+15% ST lên mục tiêu bị Làm Chậm & +15% ST cho đồng đội cạnh.",
	},
	"L05": {
		"title": "Chủ Nhân Khóa Gương",
		"build": "Tiên Phong: Chặn 2 quái, phản 14 ST Gương & kéo quái khi trượt!",
		"shift": "Xoay 2×2 90° (0 Nhiệt + Hồi 35% Máu Tiên Phong).",
		"ult": "KHÓA GƯƠNG ĐỊA CHẤN",
		"desc": "Chặn 2 quái trên lối đi, phản 14 ST Gương & kéo quái theo khi trượt! Tuyệt kỹ: Kéo Gương, Choáng 1.2s & Hồi Máu.",
		"conduit": "+25% Xuyên Giáp cho đồng đội Hàng Cao cạnh; phản 14 ST Gương.",
	},
	"L06": {
		"title": "Nhật Thực Hắc Diện",
		"build": "Hàng Cao: Hệ Vạn Năng ghép mọi Quá Tải! x1.35 Liên Kết.",
		"shift": "Trượt Hàng HOẶC Xoay 2×2 (0 Nhiệt).",
		"ult": "KỲ DỊ NHẬT THỰC",
		"desc": "Lưỡi hái hư không xuyên thấu. Hệ Vạn Năng cho mọi Quá Tải Tam Hệ. Tuyệt kỹ: Hố Đen kéo lùi quái 1.2 ô & gây Sát Thương Chuẩn.",
		"conduit": "Hệ Vạn Năng Tam Hệ, khuếch đại x1.35 Liên Kết & +1.0s thời gian Quá Tải.",
	},
	"C05": { "name": "Tia Lửa Đứt Gãy", "build": "Nổ toàn hàng 30 ST. Rút 1 thẻ nếu đang Quá Tải.", "shift": "Trượt Hàng (Không tăng Nhiệt)." },
	"C06": { "name": "Sóng Địa Chấn", "build": "Nhận +1 Lượt Trượt và +1 Năng Lượng.", "shift": "Xoay 2×2 90° (Không tăng Nhiệt)." },
	"C07": { "name": "Xung Kích Liên Kết", "build": "Kéo dài Quá Tải +2.5s & giật 24 ST quanh cụm.", "shift": "Trượt Hàng (Gây Sốc Điện 3s)." },
	"C08": { "name": "Bản Vẽ Chiến Thuật", "build": "Rút 2 thẻ bài và nhận +1 Năng Lượng.", "shift": "Xoay 2×2 90° (Làm Chậm quái gần)." },
	"C09": { "name": "Trải Dầu Nóng", "build": "Phủ Dầu lên ô Đường (-20% Tốc, +35% ST Hỏa).", "shift": "Trượt Hàng (+12 ST toàn hàng)." },
	"C10": { "name": "Khắc Ấn Gia Tốc", "build": "Khắc Gia Tốc lên ô Bệ Đá (+28% Tốc Đánh).", "shift": "Xoay 2×2 90° (Không tăng Nhiệt)." },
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


func seal_short(seal_id: String) -> String:
	if seal_id == "":
		return ""
	if SEAL_SHORT.has(seal_id):
		return String(SEAL_SHORT[seal_id].get(lang, seal_id))
	return seal_id


func format_battle_mark(raw_mark: String) -> String:
	if raw_mark == "":
		return ""
	if lang == "VI" and raw_mark.begins_with("WIN#"):
		return raw_mark.replace("WIN#", "THẮNG#").replace(" DMG", " ST")
	return raw_mark


func reason_text(code: String) -> String:
	var key := code.strip_edges().to_upper()
	if REASON_STRINGS.has(key):
		return String(REASON_STRINGS[key].get(lang, REASON_STRINGS[key].get("EN", key)))
	return key.replace("_", " ")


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


func card_micro_effect(cdef: Dictionary) -> String:
	var cid := String(cdef.get("id", ""))
	var key := cid + "_micro"
	if STRINGS.has(key):
		return t(key)
	return card_build_desc(cdef)


func legend_ult_name(lid: String, fallback: String) -> String:
	if lang == "VI" and LEGEND_VI.has(lid) and (LEGEND_VI[lid] as Dictionary).has("ult"):
		return String(LEGEND_VI[lid]["ult"])
	return fallback.replace("_", " ")


func legend_desc(ldef: Dictionary) -> String:
	var lid := String(ldef.get("id", ldef.get("def_id", "")))
	if lang == "VI" and LEGEND_VI.has(lid) and (LEGEND_VI[lid] as Dictionary).has("desc"):
		return String(LEGEND_VI[lid]["desc"])
	return String(ldef.get("desc", ""))


func legend_conduit_desc(ldef: Dictionary) -> String:
	var lid := String(ldef.get("id", ldef.get("def_id", "")))
	if lang == "VI" and LEGEND_VI.has(lid) and (LEGEND_VI[lid] as Dictionary).has("conduit"):
		return String(LEGEND_VI[lid]["conduit"])
	return String(ldef.get("conduit_desc", ""))


func wave_title(wdef: Dictionary) -> String:
	var wkey := str(int(wdef.get("wave", 0)))
	if lang == "VI" and WAVE_VI.has(wkey):
		return String(WAVE_VI[wkey]["title"])
	return String(wdef.get("title", "Wave %s" % wkey))


func wave_summary(wdef: Dictionary) -> String:
	var wkey := str(int(wdef.get("wave", 0)))
	if lang == "VI" and WAVE_VI.has(wkey):
		return String(WAVE_VI[wkey]["summary"])
	return String(wdef.get("intent_summary", ""))


func relic_name(rdef: Dictionary) -> String:
	var rid := String(rdef.get("id", ""))
	if lang == "VI" and RELIC_VI.has(rid):
		return String(RELIC_VI[rid]["name"])
	return String(rdef.get("name", rid))


func relic_short(rdef: Dictionary) -> String:
	var rid := String(rdef.get("id", ""))
	if lang == "VI" and RELIC_VI.has(rid):
		return String(RELIC_VI[rid]["short"])
	return String(rdef.get("short", ""))


func relic_desc(rdef: Dictionary) -> String:
	var rid := String(rdef.get("id", ""))
	if lang == "VI" and RELIC_VI.has(rid):
		return String(RELIC_VI[rid]["desc"])
	return String(rdef.get("desc", ""))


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
