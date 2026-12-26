class_name SDWords
extends RefCounted
## Everything the customizer shows, in four languages. The Korean text is the key; text without a translation stays Korean.

enum {KOREAN, ENGLISH, CHINESE, JAPANESE}

## Each language in its own writing.
const NAMES: PackedStringArray = ["한국어", "English", "中文", "日本語"]
const FILE := "user://sd_character_builder.cfg"

static var _table := {}
static var _current := -1


## The chosen language is remembered; the first start follows the device.
static func current() -> int:
	if _current < 0:
		var file := ConfigFile.new()
		file.load(FILE)
		_current = clampi(file.get_value("app", "language", {"ko": KOREAN, "zh": CHINESE, "ja": JAPANESE}.get(OS.get_locale_language(), ENGLISH)), 0, 3)
	return _current


static func choose(language: int, remember := true) -> void:
	_current = clampi(language, 0, 3)
	if remember:
		var file := ConfigFile.new()
		file.load(FILE)
		file.set_value("app", "language", _current)
		file.save(FILE)


## The text in the chosen language. {0} is replaced by the second text.
static func t(korean: String, inside := "") -> String:
	if _table.is_empty():
		for line in TABLE.split("\n", false):
			var row := line.split("|")
			if row.size() == NAMES.size():
				_table[row[0]] = row
	var text := korean
	if current() != KOREAN:
		# "악마 2" = the second of its kind
		var cut := korean.rfind(" ")
		var number := korean.substr(cut) if cut > 0 and korean.substr(cut + 1).is_valid_int() else ""
		var key := korean.trim_suffix(number)
		if _table.has(korean):
			text = _table[korean][current()]
		elif _table.has(key):
			text = _table[key][current()] + number
	return text.replace("{0}", inside)


# Korean | English | Chinese (simplified) | Japanese
const TABLE := """
바탕 머리|Base hair|底发|ベースヘア
앞머리|Bangs|刘海|前髪
옆머리|Side hair|鬓发|横髪
뒷머리|Back hair|后发|後ろ髪
묶은 머리|Tied hair|扎发|結び髪
잔머리|Loose strands|碎发|おくれ毛
눈 모양|Eye shape|眼型|目の形
눈썹 모양|Eyebrow shape|眉形|眉の形
입 모양|Mouth shape|嘴型|口の形
볼 홍조|Blush|腮红|頬の赤み
옆 귀|Side ears|侧耳|横の耳
머리 위 귀|Top ears|头顶耳|頭の上の耳
뿔 모양|Horn shape|角型|角の形
날개 모양|Wing shape|翅膀类型|翼の形
꼬리 모양|Tail shape|尾巴类型|しっぽの形
기본 의상|Basic outfit|基本服装|基本衣装
신발|Shoes|鞋子|靴
상의|Top|上衣|トップス
하의|Bottom|下装|ボトムス
장갑|Gloves|手套|手袋
모자|Hat|帽子|帽子
재킷|Jacket|外套|ジャケット
셔츠|Shirt|衬衫|シャツ
넥타이|Tie|领带|ネクタイ
단추|Buttons|纽扣|ボタン
바지|Pants|裤子|パンツ
치마|Skirt|裙子|スカート
상의 강철|Top steel|上衣钢甲|上半身の鋼
상의 안감|Top lining|上衣内衬|上半身の裏地
상의 장식|Top trim|上衣装饰|上半身の飾り
허리띠|Belt|腰带|ベルト
하의 강철|Bottom steel|下装钢甲|下半身の鋼
하의 안감|Bottom lining|下装内衬|下半身の裏地
하의 장식|Bottom trim|下装装饰|下半身の飾り
장갑 강철|Glove steel|手套钢甲|手袋の鋼
장갑 안감|Glove lining|手套内衬|手袋の裏地
장갑 장식|Glove trim|手套装饰|手袋の飾り
신발 강철|Shoe steel|鞋子钢甲|靴の鋼
신발 밑창|Shoe soles|鞋底|靴底
신발 장식|Shoe trim|鞋子装饰|靴の飾り
후드|Hoodie|连帽衫|パーカー
안감과 끝단|Lining and hem|内衬和下摆|裏地と裾
끈|Strings|系绳|ひも
티셔츠|T-shirt|T恤|Tシャツ
목과 소매 끝|Collar and cuffs|领口和袖口|襟と袖口
줄무늬|Stripe|条纹|ストライプ
청바지|Jeans|牛仔裤|ジーンズ
접은 밑단|Rolled hem|卷边|折り返し
박음질|Stitching|缝线|ステッチ
반바지|Shorts|短裤|ショートパンツ
핫팬츠|Hot pants|热裤|ホットパンツ
스커트|Skirt|裙子|スカート
밑단 줄|Hem stripe|下摆条纹|裾のライン
원피스|Dress|连衣裙|ワンピース
깃과 소매 끝|Collar and cuffs|衣领和袖口|襟と袖口
허리띠와 리본|Belt and ribbon|腰带和蝴蝶结|ベルトとリボン
돌핀팬츠|Dolphin shorts|运动热裤|ドルフィンパンツ
테두리|Trim|镶边|縁取り
펌프킨 팬츠|Pumpkin pants|南瓜裤|かぼちゃパンツ
밑단|Hem|下摆|裾
셔츠와 약장|Shirt and ribbons|衬衫和勋略|シャツと略綬
넥타이, 견장, 이름표|Tie, epaulettes, name tag|领带、肩章、名牌|ネクタイ、肩章、名札
금단추|Gold buttons|金纽扣|金ボタン
양말|Socks|袜子|靴下
금단추와 배지|Gold buttons and badge|金纽扣和徽章|金ボタンとバッジ
바지와 양말 줄|Shorts and sock stripes|短裤和袜子条纹|パンツと靴下のライン
옆줄과 양말|Side stripe and socks|侧条纹和袜子|サイドラインと靴下
번호|Number|号码|背番号
유니폼|Jersey|球衣|ユニフォーム
깃, 소매 끝, 번호|Collar, cuffs, number|衣领、袖口、号码|襟、袖口、背番号
옆줄과 밑단 줄|Side and hem stripes|侧边和下摆条纹|サイドと裾のライン
테두리와 옆줄|Trim and side stripe|镶边和侧条纹|縁取りとサイドライン
버클|Buckle|带扣|バックル
속옷, 소매 줄, 번호|Undershirt, sleeve stripe, number|内衫、袖条纹、号码|アンダーシャツ、袖ライン、背番号
옆줄|Side stripe|侧条纹|サイドライン
줄과 지퍼|Stripes and zipper|条纹和拉链|ラインとファスナー
겉판|Outer plates|外装甲|外装パネル
안쪽 슈트|Inner suit|内层战衣|インナースーツ
빛나는 부분|Glowing parts|发光部分|発光部
관절과 테두리|Joints and trim|关节和镶边|関節と縁取り
겉껍질|Outer shell|外壳|外殻
바디슈트|Bodysuit|连体衣|ボディスーツ
빛나는 무늬|Glowing lines|发光纹路|光る模様
어두운 부분|Dark parts|深色部分|暗い部分
옆과 뒤|Sides and back|侧面和背面|横と後ろ
챙, 단추, 끈|Brim, button, strap|帽檐、扣子、带子|つば、ボタン、ひも
앞판|Front panel|前片|前面
기본|Default|默认|標準
긴 머리|Long hair|长发|ロングヘア
포니테일|Ponytail|马尾|ポニーテール
트윈테일|Twin tails|双马尾|ツインテール
양갈래 땋기|Twin braids|双麻花辫|二つ編み
옆 가닥 없음|No side strands|无侧发|横の毛束なし
일자|Straight|齐刘海|ぱっつん
가르마|Center part|中分|センター分け
짧은 커튼|Short curtain|短八字刘海|短めカーテン
위로 세움|Spiked up|竖起|立ち上げ
스포츠|Crew cut|平头|スポーツ刈り
턱선 단발|Chin bob|齐下巴短发|あごラインボブ
짧은 머리|Short hair|短发|ショートヘア
볼 길이|Cheek length|及脸颊|頬の長さ
가슴 길이|Chest length|及胸|胸の長さ
새싹|Sprout|嫩芽|若葉
고리|Loop|发圈|輪っか
아프로|Afro|爆炸头|アフロ
투블럭|Undercut|两侧铲短|ツーブロック
짧게 민 머리|Buzz cut|寸头|丸刈り
모히칸|Mohawk|莫西干|モヒカン
귀 뒤까지|Behind the ears|到耳后|耳の後ろまで
올백|Slicked back|大背头|オールバック
볼 감싸기|Cheek framing|包脸刘海|頬を包む
옆으로 넘김|Side swept|斜刘海|横流し
흐트러짐|Messy|凌乱|無造作
한쪽 눈 가림|One eye covered|遮单眼|片目隠れ
바가지|Bowl cut|锅盖头|マッシュ
옆 가르마|Side part|侧分|横分け
퐁파두르|Pompadour|飞机头|ポンパドール
곱슬|Curly|卷发|巻き毛
드레드|Dreadlocks|脏辫|ドレッド
세 갈래 일자|Three-part|三段齐刘海|三つ分けぱっつん
빗어 넘김|Side quiff|侧梳背头|かき上げ
짧은 올백|Short slicked back|短背头|短めオールバック
짧은 스포츠|Short crew cut|短平头|短めスポーツ刈り
둥근 앞머리|Round bangs|圆弧刘海|ラウンド前髪
웨이브|Wavy|波浪|ウェーブ
긴 옆머리|Long side locks|长鬓发|長い横髪
곱슬 단발|Curly bob|卷短发|巻き髪ボブ
뻗친 단발|Flared bob|外翘短发|外ハネボブ
긴 웨이브|Long wavy|长波浪|ロングウェーブ
긴 생머리|Long straight|长直发|ロングストレート
목덜미 꼬리|Nape tail|颈后小辫|襟足テール
어깨 웨이브|Shoulder wavy|及肩波浪|肩までウェーブ
뾰족 층머리|Spiky layers|尖层次发|とがったレイヤー
어깨 길이|Shoulder length|及肩|肩の長さ
목덜미 잔머리|Short nape hair|颈后碎发|短い襟足
볼륨 단발|Airy bob|蓬松短发|ふんわりボブ
높은 포니테일|High ponytail|高马尾|高めポニーテール
낮은 포니테일|Low ponytail|低马尾|低めポニーテール
옆 포니테일|Side ponytail|侧马尾|サイドテール
한 줄 땋기|Single braid|单麻花辫|一本三つ編み
낮은 당고|Low bun|低丸子头|低めお団子
상투|Topknot|发髻|ちょんまげ
양 당고|Twin buns|双丸子头|ツインお団子
당고와 꼬리|Buns with tails|丸子头加发尾|お団子とテール
만두머리|Ribbon buns|包子头|シニヨン
이마 한 가닥|Forehead strand|额前一缕|額のひと房
정수리 삐침|Crown cowlick|头顶呆毛|アホ毛
옆 삐침|Side tuft|侧边翘发|横ハネ
활발|Lively|活泼|元気
차분|Calm|沉静|落ち着き
날카로움|Sharp|锐利|鋭い
졸림|Sleepy|困倦|眠そう
온화|Gentle|温和|穏やか
소심|Timid|胆怯|内気
얀데레|Yandere|病娇|ヤンデレ
멘헤라|Menhera|地雷系|メンヘラ
메스가키|Bratty|小恶魔|生意気
동그란 홍조|Round|圆形|丸
빗금|Lines|斜线|斜線
코까지|Across the nose|横过鼻梁|鼻まで
은은하게|Soft|淡淡的|ほんのり
사람|Human|人类|人間
긴 엘프|Long elf|长精灵耳|長いエルフ
짧은 엘프|Short elf|短精灵耳|短いエルフ
올라간 엘프|Raised elf|上翘精灵耳|上向きエルフ
수평 엘프|Level elf|水平精灵耳|水平エルフ
안드로이드|Android|仿生人|アンドロイド
짧은 안테나|Short antenna|短天线|短いアンテナ
안테나 없음|No antenna|无天线|アンテナなし
고양이|Cat|猫|猫
멍멍이|Dog|狗狗|犬
토끼|Rabbit|兔子|うさぎ
쫑긋 토끼|Upright rabbit|竖耳兔|立ち耳うさぎ
접힌 토끼|Folded rabbit|折耳兔|折れ耳うさぎ
소|Cow|牛|牛
작은 악마|Small demon|小恶魔角|小さな悪魔
휘어진 악마|Curved demon|弯恶魔角|曲がった悪魔
오니 쌍뿔|Oni pair|鬼双角|鬼の二本角
오니 외뿔|Oni single|鬼独角|鬼の一本角
수평|Level|水平|水平
U자|U shape|U形|U字
양|Ram|绵羊|羊
염소|Goat|山羊|ヤギ
사슴|Deer|鹿|鹿
개|Dog|狗|犬
늑대|Wolf|狼|狼
여우|Fox|狐狸|狐
도마뱀|Lizard|蜥蜴|トカゲ
주름 스커트|Pleated skirt|百褶裙|プリーツスカート
파워슈트|Power suit|动力装甲|パワースーツ
파워슈트 헬멧|Power suit helmet|动力装甲头盔|パワースーツのヘルメット
안드로이드 슈트 헬멧|Android suit helmet|仿生人头盔|アンドロイドのヘルメット
헬멧 껍질|Helmet shell|头盔外壳|ヘルメットの外側
테두리와 목 고리|Trim and neck ring|镶边和颈环|縁取りと首リング
바이저 유리|Visor glass|面罩玻璃|バイザーのガラス
안드로이드 슈트|Android suit|仿生人战衣|アンドロイド服
정복 바지|Formal pants|礼服裤|礼装パンツ
정복 치마|Formal skirt|礼服裙|礼装スカート
정복 재킷|Formal jacket|礼服外套|礼装ジャケット
교복 바지|School pants|校服裤|制服パンツ
교복 치마|School skirt|校服裙|制服スカート
교복 재킷|School jacket|校服外套|制服ジャケット
축구 바지|Soccer shorts|足球裤|サッカーパンツ
축구 상의|Soccer jersey|足球上衣|サッカーシャツ
농구 바지|Basketball shorts|篮球裤|バスケパンツ
농구 상의|Basketball jersey|篮球上衣|バスケシャツ
야구 바지|Baseball pants|棒球裤|野球パンツ
야구 상의|Baseball jersey|棒球上衣|野球シャツ
트레이닝 바지|Track pants|运动裤|ジャージ下
줄 스커트|Striped skirt|条纹裙|ラインスカート
넥타이 셔츠|Tie shirt|领带衬衫|ネクタイシャツ
네모 머리띠|Square ties|方形发饰|四角い髪留め
헤드셋|Headset|耳机|ヘッドセット
접힌 안쪽|Pleat inside|褶内侧|ひだの内側
접힌 안쪽 줄|Pleat stripe|褶内条纹|ひだの内側の線
깃과 단추|Collar and buttons|衣领和纽扣|襟とボタン
넥타이와 토시 줄|Tie and sleeve stripes|领带和袖套条纹|ネクタイと袖の線
팔 토시와 넥타이핀|Sleeves and tie pin|袖套和领带夹|アームカバーとタイピン
가운데 줄|Center stripe|中间条纹|中央の線
머리띠|Hair band|发带|髪留め
트레이닝 상의|Track jacket|运动上衣|ジャージ上
정장|Suit jacket|西装外套|スーツ
정장 바지|Suit pants|西裤|スーツパンツ
정장 치마|Suit skirt|西装裙|スーツスカート
판금갑옷|Plate armor|板甲|プレートアーマー
운동화|Sneakers|运动鞋|スニーカー
하이탑|High-tops|高帮鞋|ハイカット
단화|Flats|平底鞋|フラットシューズ
구두|Dress shoes|皮鞋|革靴
구두 힐|Heeled dress|高跟皮鞋|ヒール革靴
워커|Combat boots|工装靴|ワークブーツ
워커 힐|Heeled combat|高跟工装靴|ヒール作業靴
부츠|Boots|靴子|ブーツ
부츠 힐|Heeled boots|高跟靴|ヒールブーツ
하이힐|High heels|高跟鞋|ハイヒール
로퍼|Loafers|乐福鞋|ローファー
메리제인|Mary Janes|玛丽珍鞋|メリージェーン
갑옷 부츠|Armor boots|铠甲靴|鎧ブーツ
갑옷 부츠 힐|Heeled armor|高跟铠甲靴|ヒール鎧ブーツ
야구모자|Baseball cap|棒球帽|野球帽
베레모|Beret|贝雷帽|ベレー帽
수영복|Swimsuit|泳装|水着
팬티|Briefs|内裤|ブリーフ
천사|Angel|天使|天使
악마|Demon|恶魔|悪魔
새|Bird|鸟|鳥
나비 요정|Butterfly fairy|蝴蝶妖精|蝶の妖精
잠자리 요정|Dragonfly fairy|蜻蜓妖精|トンボの妖精
로봇|Robot|机器人|ロボット
드래곤|Dragon|龙|ドラゴン
뱀 (검은 동공)|Snake: black|蛇瞳（黑）|蛇（黒い瞳孔）
뱀 (금색 동공)|Snake: gold|蛇瞳（金）|蛇（金の瞳孔）
뱀 (흰색 동공)|Snake: white|蛇瞳（白）|蛇（白い瞳孔）
파랑|Blue|蓝色|青
하늘|Sky blue|天蓝|水色
청록|Teal|青绿|青緑
초록|Green|绿色|緑
연두|Yellow green|黄绿|黄緑
금색|Gold|金色|金色
주황|Orange|橙色|オレンジ
갈색|Brown|棕色|茶色
빨강|Red|红色|赤
분홍|Pink|粉色|ピンク
보라|Purple|紫色|紫
회색|Grey|灰色|灰色
길이|Length|长度|長さ
위아래 각도|Vertical angle|上下角度|上下の角度
뒤로 젖힘|Tilt back|后仰|後ろへの傾き
간격|Spacing|间距|間隔
높이|Height|高度|高さ
앞뒤|Front / back|前后|前後
두께|Thickness|厚度|厚み
최대 두께|Max thickness|最大厚度|最大の厚み
풍성함|Volume|蓬松度|ボリューム
앞뒤 각도|Swing angle|前后角度|前後の角度
위아래 휘어짐|Vertical curve|上下弯曲|上下の反り
위아래|Up / down|上下|上下
좌우 간격|Spacing|左右间距|左右の間隔
눈 전체 각도|Eye angle|眼睛整体角度|目全体の角度
윗속눈썹 각도|Upper lash angle|上睫毛角度|上まつげの角度
너비|Width|宽度|幅
세로 크기|Vertical size|纵向大小|縦の大きさ
각도|Angle|角度|角度
굵기|Thickness|粗细|太さ
휘어짐|Curve|弯曲|曲がり
어깨 너비|Shoulder width|肩宽|肩幅
가슴 볼륨|Chest volume|胸部体积|胸のボリューム
허리 너비|Waist width|腰宽|腰の幅
골반 너비|Hip width|臀宽|骨盤の幅
발목 바깥 각도|Ankle turnout|脚踝外张|足首の開き
저장|Save|保存|保存
폴리곤: {0}|Polygons: {0}|多边形: {0}|ポリゴン: {0}
머리|Head|头部|頭
바디|Body|身体|ボディ
의상|Outfit|服装|衣装
장비|Gear|装备|装備
동작|Motion|动作|動き
일상|Everyday|日常|日常
전투|Fight|战斗|戦闘
동작 재생|Play a motion|播放动作|動きを再生
정지|Stop|停止|停止
가만히 서기|Stand|站立|立つ
걷기|Walk|走路|歩く
뛰기|Run|跑步|走る
점프|Jump|跳跃|ジャンプ
댄스 1|Dance 1|舞蹈 1|ダンス 1
댄스 2|Dance 2|舞蹈 2|ダンス 2
손 흔들기|Wave|挥手|手を振る
검 자세|Sword stance|持剑姿势|剣の構え
베기|Slash|挥砍|斬る
찌르기|Thrust|突刺|突く
방패 막기|Shield block|盾牌格挡|盾で防ぐ
막다가 맞기|Block a hit|格挡受击|盾で受ける
맞기|Get hit|受击|被弾
권총 조준|Aim pistol|手枪瞄准|ピストルを構える
권총 쏘기|Shoot pistol|手枪射击|ピストルを撃つ
소총 조준|Aim rifle|步枪瞄准|ライフルを構える
소총 쏘기|Shoot rifle|步枪射击|ライフルを撃つ
검|Sword|剑|剣
방패|Shield|盾牌|盾
권총|Pistol|手枪|ピストル
소총|Rifle|步枪|ライフル
칼날|Blade|剑刃|刃
손잡이|Grip|握把|グリップ
장식|Ornament|装饰|飾り
보석|Gem|宝石|宝石
앞면|Front|正面|表面
뒷면|Back side|背面|裏面
몸체|Body|主体|本体
금속 부분|Metal parts|金属部分|金属部分
나무 부분|Wooden parts|木质部分|木の部分
렌즈|Lens|镜片|レンズ
왼손|Left hand|左手|左手
오른손|Right hand|右手|右手
등|Back|背部|背中
허리|Waist|腰部|腰
좌우 위치|Left / right|左右位置|左右の位置
위아래 위치|Height|上下位置|上下の位置
앞뒤 위치|Front / back|前后位置|前後の位置
앞뒤 기울기|Tilt front / back|前后倾斜|前後の傾き
좌우 기울기|Tilt sideways|左右倾斜|左右の傾き
돌리기|Turn|旋转|回転
크기|Size|大小|大きさ
헤어|Hair|头发|髪
눈|Eyes|眼睛|目
눈썹|Eyebrows|眉毛|眉
입|Mouth|嘴巴|口
홍조|Blush|腮红|チーク
귀|Ears|耳朵|耳
뿔|Horns|角|角
몸|Body|身体|体
날개|Wings|翅膀|翼
꼬리|Tail|尾巴|しっぽ
피부|Skin|皮肤|肌
머리카락|Hair|头发|髪
머리끈|Hair tie|发绳|ヘアゴム
기본 끈|Basic tie|基本发绳|基本のゴム
속눈썹|Eyelashes|睫毛|まつげ
흰자|Eye white|眼白|白目
뿔 포인트|Horn accent|角点缀|角のアクセント
기계 밝은 부분|Machine light parts|机械浅色部分|機械の明るい部分
기계 어두운 부분|Machine dark parts|机械深色部分|機械の暗い部分
램프|Lamp|灯|ランプ
귀 털|Ear fur|耳毛|耳の毛
귀 안쪽|Inner ear|耳内|耳の内側
귀 포인트|Ear accent|耳朵点缀|耳のアクセント
날개 보조|Wing secondary|翅膀辅色|翼のサブ
날개 선|Wing lines|翅膀线条|翼のライン
날개 막|Wing membrane|翼膜|翼の膜
날개 포인트|Wing accent|翅膀点缀|翼のアクセント
꼬리 보조|Tail secondary|尾巴辅色|しっぽのサブ
꼬리 포인트|Tail accent|尾巴点缀|しっぽのアクセント
신발 색1|Shoe color 1|鞋子颜色1|靴の色1
신발 색2|Shoe color 2|鞋子颜色2|靴の色2
신발 끈색|Shoelace color|鞋带颜色|靴ひもの色
웃음|Smile|微笑|笑顔
말하기|Talk|说话|話す
슬픔|Sad|悲伤|悲しみ
눈 감기|Eyes closed|闭眼|目を閉じる
놀람|Surprise|惊讶|驚き
내 캐릭터|My character|我的角色|マイキャラクター
캐릭터 꾸미기|Character maker|角色装扮|キャラクター作成
전신|Full body|全身|全身
얼굴|Face|脸部|顔
여자|Female|女|女性
남자|Male|男|男性
랜덤|Random|随机|ランダム
처음으로|Reset|重置|リセット
색 코드|Color code|颜色代码|カラーコード
{0} 조절|{0}: adjust|{0}调整|{0}の調整
조절 되돌리기|Undo adjustments|还原调整|調整を戻す
체형|Body shape|体型|体型
체형 되돌리기|Reset body shape|还原体型|体型を戻す
자세|Pose|姿势|ポーズ
목 길이|Neck length|脖子长度|首の長さ
팔 내리기|Lower arms|放下手臂|腕を下げる
이름|Name|名称|名前
캐릭터 이름|Character name|角色名称|キャラクター名
덮어쓰기|Overwrite|覆盖保存|上書き保存
저장하기|Save|保存|保存する
저장했습니다: {0}|Saved: {0}|已保存：{0}|保存しました：{0}
GLB로 내보내기|Export as GLB|导出为GLB|GLBで書き出す
하나로 합치기|Merge into one|合并为一体|ひとつにまとめる
합치기 풀기|Undo merge|取消合并|まとめを解除
그리기 횟수: {0}|Draw calls: {0}|绘制次数: {0}|描画回数: {0}
내보낸 폴더 열기|Open export folder|打开导出文件夹|書き出しフォルダを開く
저장한 캐릭터|Saved characters|已保存的角色|保存したキャラクター
불러왔습니다: {0}|Loaded: {0}|已读取：{0}|読み込みました：{0}
정말 삭제할까요? 한 번 더 누르면 지워집니다|Really delete? Press once more to delete|确定删除吗？再按一次即删除|本当に削除しますか？もう一度押すと消えます
'{0}' 삭제|Delete '{0}'|删除“{0}”|「{0}」を削除
삭제했습니다: {0}|Deleted: {0}|已删除：{0}|削除しました：{0}
실패했습니다: {0}|Failed: {0}|失败：{0}|失敗しました：{0}
{0} (모자를 쓴 동안 숨김)|{0} (hidden under the hat)|{0}（戴帽时隐藏）|{0}（帽子の着用中は非表示）
없음|None|无|なし
눈동자 좌우|Look sideways|视线左右|視線 左右
눈동자 위아래|Look up/down|视线上下|視線 上下
눈동자 모양|Pupil shape|瞳孔形状|瞳の形
눈동자 색|Iris color|瞳色|瞳の色
{0} 색|{0} color|{0}颜色|{0}の色
원래|Original|原色|元の色
마족|Demon|魔族|魔族
직접|Custom|自定义|指定
색상|Hue|色相|色相
진하기|Saturation|饱和度|彩度
밝기|Brightness|亮度|明るさ
무희|Dancer|舞姬|踊り子
마녀|Witch|女巫|魔女
엘프|Elf|精灵|エルフ
민소매 엘프|Elf vest|无袖精灵|袖なしエルフ
마녀 모자|Witch hat|女巫帽|魔女帽
버클 마녀 모자|Buckle witch|带扣女巫帽|バックル魔女帽
띠|Band|帽带|リボン
조끼|Vest|马甲|ベスト
윗옷|Top|上衣|上着
금장식|Gold trim|金饰|金の飾り
바지와 보석|Pants and gem|裤子和宝石|パンツと宝石
허리띠와 천|Belt and cloth|腰带和布|ベルトと布
팔찌 가운데|Bracelet center|手镯中部|腕輪の中央
깃과 프릴|Collar and frills|衣领和荷叶边|襟とフリル
망토|Cape|披风|マント
속치마|Petticoat|衬裙|ペチコート
프릴|Frills|荷叶边|フリル
양말 줄|Sock stripes|袜子条纹|靴下のしま
접힌 단과 양말|Cuffs and socks|翻边和袜子|折り返しと靴下
허리띠와 끈|Belt and laces|腰带和系带|ベルトとひも
깃|Collar|衣领|襟
"""
