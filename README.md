# UCI Builder for Q-SYS

**Design, host, and operate custom browser-based control panels entirely from a Q-SYS Core. No external web server required.**

[English](#english) | [日本語](#日本語)

---

<a id="english"></a>

## English

### Overview

UCI Builder is a Q-SYS plugin (`.qplug`) that turns your Core into a web server and ships with a full browser-based freeform editor. You design a control panel in your browser, save it to the Core, and operate it from any phone, tablet, or PC on the network. Because the panel talks to the Core directly, there is nothing else to install, host, or maintain.

| | |
|---|---|
| Version | 0.429.0 |
| Author | Hori Shogo (HoSho) |
| Tested with | Q-SYS Designer v10.5.2 |
| License | MIT |

### Why UCI Builder?

- **Zero extra infrastructure.** The Core serves the pages and the panel controls the Core. No PC, Raspberry Pi, or cloud service is needed.
- **Design in the browser.** Edit layouts live, with no round trip through Designer's UCI editor.
- **Works with any component.** Anything with a Code Name can be placed on a panel.
- **Open and editable.** The web app is stored as plain code in the plugin, so you can read it, change it, and upload your own version.

### Features

**Hosting and connectivity**

- Serves `index.html`, `qrwc.js`, `app.js`, `builder.js`, and `style.css` from the Core's `media` folder (or the design folder when emulating).
- Real-time control through **Q-SYS Remote WebSocket Control (QRWC)** over `ws` or `wss`.
- Components that QRWC cannot see (for example, Script Access set to *Script only*) are read and written automatically through the plugin's built-in HTTP API.
- **Emulation support.** In Designer emulation the browser polls the HTTP API, so you can build and test a panel before the hardware exists. The server listens on all interfaces, so LAN devices can connect to an emulated design.
- Up to 64 simultaneous browser clients.
- Optional browser login (Basic auth) using the access token as the password.

**Builder (in-browser editor)**

- Three-pane canvas editor with an inspector.
- Multiple pages, layers, grouping, alignment tools, snapping, and undo/redo.
- Per-page options such as backgrounds and header/hint visibility.
- Edit mode can be switched on or off from Designer (**Browser Edit**) so end users never see the editor.

**Widgets**

- Faders and sliders, knobs, meters, switches, momentary buttons, triggers, LEDs, and indicators.
- Text boxes, text blocks, headers, list boxes, and combo boxes.
- Hotspots and regions.
- **RTA views** driven by frequency, level, and peak vectors.
- **Video and camera sources**: WHEP, HLS, MJPEG, RTSP relay streams, plain video files, and Q-SYS camera snapshots.

**2D and 3D layouts**

- Import `.glb`, `.gltf`, `.obj`, `.fbx`, and `.blueprint3d` models. For `.obj` and `.gltf`, the `.mtl`, `.bin`, and texture files can be selected together.
- Place controls on a 3D scene and orbit around it.
- Store the 2D layout and the 3D scene separately, and choose which view is shown during operation.

**Project management**

- **Export ZIP / Import ZIP** the whole project (2D layout, 3D scene with models, settings, assets).
- **Publish to Core / Load from Core** directly from the editor.
- Custom assets and icon fonts (`font1` to `font5`) are supported.

### Requirements

- Q-SYS Core, or Q-SYS Designer in emulation mode
- Q-SYS Designer **v10.5.2** (tested)
- A Core account with an **Access Token**
  *Core Manager → Access Management → Access Tokens → + New Token*
- **Q-SYS Remote WebSocket Control** enabled
  *Core Manager → Network → Services → Management*

### Installation

1. Copy `UCI-Builder-v0.429.qplug` into your Q-SYS plugin folder:
   - Windows: `Documents\QSC\Q-SYS Designer\Plugins`
   - macOS: `~/Documents/QSC/Q-SYS Designer/Plugins`
2. Restart Q-SYS Designer.
3. Find the plugin in the Schematic Library under **Tools → UCI Builder**.

### Quick Start

1. Drag **UCI Builder** into your design.
2. Add the components you want to control and give each one a **Code Name**.
3. Paste your Core Access Token into **Token** (use the eye button to show or hide it).
4. Enter a **Directory Name** and click **Directory Create**.
5. Click **Upload** to write the web files to the Core.
6. Choose **Connection Type** (`ws` or `wss`). **Port** defaults to `8090`.
7. Switch **Run** on.
8. Open `http://<core-ip>:8090/` in a browser.
9. Turn on **Browser Edit** to show the Builder button, then design your panel.

> On the first upload, a folder named after the Directory Name is created directly under the Core root.

### Plugin Controls

| Control | Type | Description |
|---|---|---|
| Run | Toggle | Start or stop the web server |
| Browser Edit | Toggle | Show or hide the Builder button in the browser |
| Token | Text | Core access token |
| Show | Toggle | Reveal or mask the token |
| Directory Name | Text | Folder on the Core that holds the web files |
| Directory Create | Trigger | Create the folder |
| Directory Remove | Trigger | Remove the folder (asks for confirmation) |
| Delete WebServer Folder | Trigger | Remove the `WebServer` data folder (asks for confirmation) |
| Upload | Trigger | Write the code controllers to the Core as web files |
| Edit | Trigger | Load files from the Core into the code controllers, or load embedded defaults when none exist |
| Overwrite Default | Trigger | Replace the code controllers with the embedded default web app |
| Connection Type | Combo | `ws` or `wss` |
| Port | Knob | Listening port (1 to 65535, default 8090) |
| Except Name | Text | Code Names to exclude from the panel, separated by commas |
| Status | Indicator | Server status and log output |

Server controls (Connection Type, Directory buttons) are disabled while the server is running.

### Customizing the Web App

The web assets are held in **Control Script v2 / Embedded Code** components with these Code Names:

| Code Name | File |
|---|---|
| `html` | `index.html` |
| `qrwc` | `qrwc.js` |
| `app` | `app.js` |
| `builder` | `builder.js` |
| `css` | `style.css` |

Workflow:

1. Click **Edit** to pull the current files (or the defaults) into the code controllers.
2. Edit them in Designer.
3. Click **Upload** to publish your version to the Core.
4. Click **Overwrite Default** at any time to go back to the shipped version.

### Files Stored on the Core

All data is kept under `media/WebServer/` on a real Core (`design/WebServer/` in emulation):

| File | Contents |
|---|---|
| `WebServerLayout.json` | 2D panel layout |
| `WebServerScene3D.json` | 3D scene |
| `WebServerView.json` | Selected operating view |
| `WebServerToken.json` | Saved access token |
| `WebServerHidden.json` | Legacy visibility list (read only as a fallback) |
| `assets/` | Uploaded images, fonts, and models |

Files from older versions (stored directly under `media/`) are still read as a fallback.

### HTTP API

The built-in server exposes these endpoints for the browser app:

| Endpoint | Method | Purpose |
|---|---|---|
| `/api/components` | GET | Component and control values |
| `/api/set` | POST | Write a control value |
| `/api/choices` | GET | Combo box choices |
| `/api/vectors` | GET | RTA vector data |
| `/api/layout` | GET / POST | Load or save the 2D layout |
| `/api/view` | GET / POST | Load or save the operating view |
| `/api/assets` | GET | List uploaded assets |
| `/api/fonts` | GET | List fonts |
| `/api/token` | GET | Token status |
| `/api/project/*` | various | Project assets, commit, and abort |

### Troubleshooting

| Symptom | Check |
|---|---|
| The page does not load | Confirm **Run** is on, the **Port** is reachable, and **Upload** has been done at least once. |
| Page loads but values do not update | Confirm Q-SYS Remote WebSocket Control is enabled and the **Token** is correct. |
| A component is missing from the panel | Confirm it has a Code Name and is not listed in **Except Name**. |
| `wss` fails | Use `ws` on a trusted LAN, or make sure the Core's certificate is trusted by the browser. |
| Components with Script Access set to *Script only* | These are served through the HTTP API automatically. No action is needed. |
| Builder button is not visible | Turn **Browser Edit** on. |

### Security Notes

- Browser login is off by default. If the panel can be reached from outside a trusted network, turn on `REQUIRE_LOGIN` in the script, or restrict access at the network level.
- The access token is stored on the Core in `WebServerToken.json`. Use a token with the minimum permissions you need.

### License

Released under the [MIT License](LICENSE).

You are free to use, modify, and redistribute this plugin. If you make improvements or derivative works, I'd be glad to hear about it, though it is not required. A mention of the original project is also appreciated.

### Contact

Questions, bug reports, or news about your modifications are welcome:

- GitHub Issues / Discussions
- Email: nocodetemple@gmail.com

### Disclaimer

Unofficial community plugin. Not affiliated with or endorsed by QSC. Q-SYS is a trademark of QSC, LLC. Use at your own risk, and test thoroughly before deploying to production systems.

---

<a id="日本語"></a>

## 日本語

### 概要

UCI Builder は、Core をWebサーバーに変え、ブラウザで動くフリーフォームエディタまで内蔵した Q-SYS プラグイン(`.qplug`)です。ブラウザ上でコントロールパネルを設計してCoreに保存すれば、ネットワーク上のスマホ、タブレット、PCから操作できます。パネルはCoreと直接通信するため、追加でインストール、ホスティング、保守するものはありません。

| | |
|---|---|
| バージョン | 0.429.0 |
| 作者 | Hori Shogo (HoSho) |
| 動作確認 | Q-SYS Designer v10.5.2 |
| ライセンス | MIT |

### 特長

- **追加インフラ不要**: ページの配信もCoreの制御もCoreだけで完結します。PC、Raspberry Pi、クラウドは不要です。
- **ブラウザで設計**: DesignerのUCIエディタを経由せず、レイアウトをその場で編集できます。
- **どのコンポーネントでも**: Code Name を持つものなら何でもパネルに配置できます。
- **オープンで編集可能**: Webアプリはプラグイン内にプレーンなコードとして保持されており、読む、変更する、自分の版をアップロードする、が可能です。

### 機能

**配信と接続**

- `index.html`、`qrwc.js`、`app.js`、`builder.js`、`style.css` をCoreの `media` フォルダ(エミュレーション時はデザインフォルダ)から配信します。
- **Q-SYS Remote WebSocket Control(QRWC)** による `ws` / `wss` のリアルタイム制御に対応します。
- QRWCから見えないコンポーネント(Script Access が *Script only* など)は、内蔵のHTTP API経由で自動的に読み書きします。
- **エミュレーション対応**: Designerのエミュレーション中はブラウザがHTTP APIをポーリングするため、実機がなくてもパネルを作成、検証できます。全インターフェースで待ち受けるので、LAN内の端末からも接続できます。
- 同時接続は最大64クライアントです。
- アクセストークンをパスワードにした、任意のブラウザログイン(Basic認証)が使えます。

**Builder(ブラウザ内エディタ)**

- インスペクタ付きの3ペインキャンバスエディタ
- 複数ページ、レイヤー、グループ化、整列ツール、スナップ、Undo/Redo
- ページごとの背景やヘッダ/ヒント表示などのオプション
- Designer側の **Browser Edit** でエディタの表示をオン/オフでき、エンドユーザーにエディタを見せない運用ができます。

**ウィジェット**

- フェーダー/スライダー、ノブ、メーター、スイッチ、モーメンタリボタン、トリガー、LED、インジケーター
- テキストボックス、テキストブロック、ヘッダ、リストボックス、コンボボックス
- ホットスポット、リージョン
- 周波数、レベル、ピークの各ベクターで動く **RTA表示**
- **映像/カメラ**: WHEP、HLS、MJPEG、RTSPリレー、動画ファイル、Q-SYSカメラのスナップショット

**2D/3Dレイアウト**

- `.glb`、`.gltf`、`.obj`、`.fbx`、`.blueprint3d` を読み込めます。`.obj` と `.gltf` は、`.mtl`、`.bin`、テクスチャ画像をまとめて選択できます。
- 3Dシーン上にコントロールを配置し、視点を回転して操作できます。
- 2Dレイアウトと3Dシーンは別々に保存され、運用時にどちらを表示するか選べます。

**プロジェクト管理**

- **Export ZIP / Import ZIP**: 2Dレイアウト、3Dシーン(モデル込み)、設定、アセットをまとめて書き出し/読み込みできます。
- **Publish to Core / Load from Core**: エディタから直接Coreへ公開、読み込みできます。
- 独自アセットとアイコンフォント(`font1` 〜 `font5`)に対応します。

### 必要環境

- Q-SYS Core、またはエミュレーションモードの Q-SYS Designer
- Q-SYS Designer **v10.5.2**(動作確認済み)
- **アクセストークン**を持つCoreアカウント
  *Core Manager → Access Management → Access Tokens → + New Token*
- **Q-SYS Remote WebSocket Control** の有効化
  *Core Manager → Network → Services → Management*

### インストール

1. `UCI-Builder-v0.429.qplug` を Q-SYS のプラグインフォルダにコピーします。
   - Windows: `ドキュメント\QSC\Q-SYS Designer\Plugins`
   - macOS: `~/Documents/QSC/Q-SYS Designer/Plugins`
2. Q-SYS Designer を再起動します。
3. Schematic Library の **Tools → UCI Builder** から追加します。

### クイックスタート

1. デザインに **UCI Builder** を配置します。
2. 操作したいコンポーネントを置き、それぞれに **Code Name** を設定します。
3. **Token** にCoreのアクセストークンを貼り付けます(目のボタンで表示/非表示を切り替え)。
4. **Directory Name** を入力して **Directory Create** をクリックします。
5. **Upload** をクリックして、WebファイルをCoreに書き込みます。
6. **Connection Type**(`ws` / `wss`)を選びます。**Port** の既定値は `8090` です。
7. **Run** をオンにします。
8. ブラウザで `http://<CoreのIP>:8090/` を開きます。
9. **Browser Edit** をオンにするとBuilderボタンが表示されるので、パネルを設計します。

> 初回のアップロードでは、Directory Name と同名のフォルダがCoreのルート直下に作成されます。

### プラグインのコントロール

| コントロール | 種類 | 説明 |
|---|---|---|
| Run | トグル | Webサーバーの開始/停止 |
| Browser Edit | トグル | ブラウザ上のBuilderボタンの表示/非表示 |
| Token | テキスト | Coreのアクセストークン |
| Show | トグル | トークンの表示/マスク |
| Directory Name | テキスト | Webファイルを置くCore上のフォルダ名 |
| Directory Create | トリガー | フォルダの作成 |
| Directory Remove | トリガー | フォルダの削除(確認あり) |
| Delete WebServer Folder | トリガー | `WebServer` データフォルダの削除(確認あり) |
| Upload | トリガー | コードコントローラの内容をWebファイルとしてCoreに書き込み |
| Edit | トリガー | Coreのファイルをコードコントローラに読み込み。無ければ内蔵の既定値を読み込み |
| Overwrite Default | トリガー | コードコントローラを内蔵の既定Webアプリに置き換え |
| Connection Type | コンボ | `ws` または `wss` |
| Port | ノブ | 待ち受けポート(1〜65535、既定値 8090) |
| Except Name | テキスト | パネルから除外する Code Name(カンマ区切り) |
| Status | インジケーター | サーバーの状態とログ |

サーバー稼働中は、Connection Type とDirectory系ボタンは操作できません。

### Webアプリのカスタマイズ

Webアセットは、次の Code Name を持つ **Control Script v2 / Embedded Code** コンポーネントに格納されています。

| Code Name | ファイル |
|---|---|
| `html` | `index.html` |
| `qrwc` | `qrwc.js` |
| `app` | `app.js` |
| `builder` | `builder.js` |
| `css` | `style.css` |

手順:

1. **Edit** をクリックして、現在のファイル(無ければ既定値)をコードコントローラに読み込みます。
2. Designerで編集します。
3. **Upload** をクリックして、自分の版をCoreに公開します。
4. 元に戻すときは **Overwrite Default** をクリックします。

### Core上に保存されるファイル

データは、実機では `media/WebServer/`、エミュレーション時は `design/WebServer/` に保存されます。

| ファイル | 内容 |
|---|---|
| `WebServerLayout.json` | 2Dパネルのレイアウト |
| `WebServerScene3D.json` | 3Dシーン |
| `WebServerView.json` | 選択中の運用ビュー |
| `WebServerToken.json` | 保存したアクセストークン |
| `WebServerHidden.json` | 旧形式の表示リスト(フォールバックとしてのみ読み込み) |
| `assets/` | アップロードした画像、フォント、モデル |

旧バージョンが `media/` 直下に保存したファイルも、フォールバックとして読み込まれます。

### HTTP API

内蔵サーバーは、ブラウザアプリ向けに次のエンドポイントを公開しています。

| エンドポイント | メソッド | 用途 |
|---|---|---|
| `/api/components` | GET | コンポーネントとコントロールの値 |
| `/api/set` | POST | コントロール値の書き込み |
| `/api/choices` | GET | コンボボックスの選択肢 |
| `/api/vectors` | GET | RTAのベクターデータ |
| `/api/layout` | GET / POST | 2Dレイアウトの読み込み/保存 |
| `/api/view` | GET / POST | 運用ビューの読み込み/保存 |
| `/api/assets` | GET | アップロード済みアセット一覧 |
| `/api/fonts` | GET | フォント一覧 |
| `/api/token` | GET | トークンの状態 |
| `/api/project/*` | 各種 | プロジェクトのアセット、コミット、中止 |

### トラブルシューティング

| 症状 | 確認すること |
|---|---|
| ページが開かない | **Run** がオンか、**Port** に到達できるか、**Upload** を一度実行したかを確認してください。 |
| 開くが値が更新されない | Q-SYS Remote WebSocket Control が有効か、**Token** が正しいかを確認してください。 |
| コンポーネントがパネルに出ない | Code Name が設定されているか、**Except Name** に入っていないかを確認してください。 |
| `wss` で接続できない | 信頼できるLANでは `ws` を使うか、Coreの証明書がブラウザで信頼されているかを確認してください。 |
| Script Access が *Script only* のコンポーネント | HTTP API経由で自動的に扱われます。対応は不要です。 |
| Builderボタンが見えない | **Browser Edit** をオンにしてください。 |

### セキュリティについて

- ブラウザログインは既定でオフです。信頼できないネットワークからパネルに到達できる場合は、スクリプト内の `REQUIRE_LOGIN` をオンにするか、ネットワーク側でアクセスを制限してください。
- アクセストークンはCore上の `WebServerToken.json` に保存されます。必要最小限の権限のトークンを使ってください。

### ライセンス

[MIT License](LICENSE) で公開しています。

自由に使用・改変・再配布できます。改変や改良をした場合は、ご連絡いただけると嬉しいです(義務ではありません)。元プロジェクトに言及していただけるとさらに励みになります。

### 連絡先

質問、不具合報告、改変のご報告などはお気軽にどうぞ。

- GitHub の Issues / Discussions
- メール: nocodetemple@gmail.com

### 免責

非公式のコミュニティプラグインです。QSC社とは無関係です。Q-SYS は QSC, LLC の商標です。自己責任でご利用ください。本番環境に導入する前に、十分にテストしてください。
