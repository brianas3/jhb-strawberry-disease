# JHB 草莓病害影像分類：目前進度

## 網頁前端（Strawberry Disease Advisor）

`app/` 是沿用另一組（害蟲偵測）Flutter 前端設計改寫的病害辨識網頁：上傳 → 預覽 → Top-3 病害與信心度 → 病害資訊 → 治療選項（僅供參考）→ 本機歷史紀錄。
網頁由後端一起提供（同一個網址），所以只要啟動後端就能開啟前端。

### 如何開啟前端（第一次）

需要：Python 3.11、[Flutter SDK](https://docs.flutter.dev/get-started/install)（Mac：`brew install --cask flutter`）、Supabase 的 publishable（或 `anon`）key，向 Brian 或從 Supabase Dashboard 取得。**不要使用 service-role key，也不要把 key 寫進程式碼或 commit。**

1. 後端環境（只需做一次，指令同上方 API 區段）：建立 `.venv` 並安裝 `requirements.txt`。
2. 建置前端（只需做一次，改了 `app/` 才要重建）：

   ```bash
   cd app
   flutter pub get
   flutter build web --release
   cd ..
   ```

3. 啟動後端與網頁：

   - **Mac / Linux**：在專案根目錄建立 `.env`（已被 git 忽略），內容兩行：

     ```
     SUPABASE_URL=https://keboporvyptymosnrcdv.supabase.co
     SUPABASE_KEY=<你的 publishable key>
     ```

     然後執行 `scripts/serve.sh`。
   - **Windows PowerShell**：

     ```powershell
     $env:SUPABASE_URL = 'https://keboporvyptymosnrcdv.supabase.co'
     $env:SUPABASE_KEY = Read-Host 'Supabase publishable key'
     .venv/Scripts/python.exe -m uvicorn src.api:app
     ```

4. 瀏覽器開啟 **http://127.0.0.1:8000/**（API 文件在 `/docs`）。

使用提醒：

- 第一次辨識要載入 DINOv2 模型（第一次還要從 Hugging Face 下載），約 30 秒到數分鐘，之後很快。
- 看到「Treatment information is unavailable」代表後端連不上 Supabase，請檢查 key 與網路。
- 若網址打開是 API 的 404 而不是網頁，代表尚未執行步驟 2（`app/build/web` 不存在）。
- 在手機上看：手機與電腦連同一個 Wi-Fi，後端加 `--host 0.0.0.0`（Mac/Linux 用 `HOST=0.0.0.0 scripts/serve.sh`），手機開 `http://<電腦 IP>:8000/`；相機功能需要 HTTPS，因此手機上請用「上傳照片」。
- 測試前端：`cd app && flutter test`。

架構、測試結果與未解決問題見 [`docs/FRONTEND_INTEGRATION.md`](docs/FRONTEND_INTEGRATION.md)。

## 病害辨識與藥品查詢 API

在專案根目錄執行以下 PowerShell 指令。從 Supabase Dashboard 複製專案的
publishable key，或使用舊版 `anon` key。

```powershell
python -m venv .venv
.venv/Scripts/python.exe -m pip install -r requirements.txt
$env:SUPABASE_URL = 'https://keboporvyptymosnrcdv.supabase.co'
$env:SUPABASE_KEY = Read-Host 'Supabase publishable key'
.venv/Scripts/python.exe -m uvicorn src.api:app
```

啟動後開啟 http://127.0.0.1:8000/docs 可互動測試。第一次辨識會載入
`models/probe_best.joblib`，並從 Hugging Face 下載 `facebook/dinov2-small`（已有快取時可使用快取）。
API 使用原圖、水平翻轉、垂直翻轉、旋轉 90 度四種視角，平均溫度校準後的機率。

- `POST /api/predict` 接收 multipart 的 `file` 欄位，回傳 Top 3 和每種病害的治療資料。圖片上限為 10 MiB、2,500 萬像素。
- `POST /api/treatment/multi` 接收 1 至 15 筆含 `model_label` 與 `probability` 的預測，依 0 至 1 的數值機率排序，回傳最多 3 筆。

目前模型只能對輸入圖片做 15 種草莓病害之間的相對分類，尚未具備非草莓圖片拒絕能力。
非草莓照片、圖表或看不清病徵的照片也可能得到高分。最高預測機率無法用來判斷
圖片是否含有草莓。圖片辨識成功的回應最外層含有以下欄位：

- `image_suitability_status: "not_evaluated"` 表示尚未評估圖片是否適合草莓病害辨識。
- `prediction_use: "research_only"` 表示前三名病害與機率僅供研究使用。

`/api/treatment/multi` 維持原有回應格式。使用嚴格 JSON 欄位驗證的圖片辨識客戶端
須接受這兩個新增欄位。

```powershell
curl.exe -F "file=@C:/path/to/strawberry.jpg" http://127.0.0.1:8000/api/predict

$body = @{ predictions = @(
    @{ model_label = 'leaf_scorch'; probability = 0.10 }
    @{ model_label = 'gray_mold'; probability = 0.65 }
    @{ model_label = 'powdery_mildew'; probability = 0.20 }
) } | ConvertTo-Json -Depth 4
Invoke-RestMethod -Method Post -Uri http://127.0.0.1:8000/api/treatment/multi -ContentType 'application/json' -Body $body
```

兩個端點皆回傳 `predictions`。每筆包含排名、機率、病害中英文名稱與症狀，以及
`treatments` 中的施用量、方法、產品有效成分、圖片、標籤與技術資料 PDF。
資料庫中的驗證狀態、來源及當地登記狀態照原值回傳，整份治療資料標示為
`reference_only`（僅供參考）。缺少病害或藥品時，該筆仍保留並附上 `issues`。
若資料庫的 `symptoms` 或 `application_rate` 為空值，對應欄位會原樣回傳 JSON `null`。
機率格式錯誤回傳 HTTP 422，Supabase 連線或查詢失敗回傳 HTTP 503。

執行 API 回歸測試（使用模擬的模型與 Supabase 資料）：

```powershell
.venv/Scripts/python.exe -m unittest discover -s tests
```

JH Biotech（JHB）草莓病害影像辨識專案（GenAI 課程，2027 Fall）。
本 repo 只放程式碼與分析報告，**不含影像資料集**（資料為網路蒐集，另有授權疑慮；放在本機 `JHB training dataset/`）。

> 更新日期：2026-12-03。本次 DINOv2 探針使用 15 類、989 張 test 的群組感知固定切分。資料均為網路蒐集，尚無獨立田間外部測試集，以下結果僅供研究原型評估。

## 1. 資料集概況

- 目前資料集有 6,609 張、15 個類別；第 7、8、9 類分別為 126、520、662 張。
- **嚴重不平衡**：Leaf Scorch（11）佔 39.2%，Macrophomina（2）只有 14 張，最大與最小約 185:1。
- 0 張無法解碼。最新稽核列出 2,161 個完全重複群組、2,345 個多圖重複群組；詳見 [`reports/data_audit_2026-12-03.md`](reports/data_audit_2026-12-03.md)。
- 現行 manifest 有 **60 個跨類別衝突群組、共 159 張圖片**標記為 `label_conflict=1`，均在 train split；同一圖片出現在多個類別的標籤可能有誤。
- **來源捷徑風險**：第 3、4 類全是 419×419，第 11 類 75% 是 256×256（Kaggle、iNaturalist）。模型可能學到「來源與解析度」而不是病徵。

詳見本次稽核 [`reports/data_audit_2026-12-03.md`](reports/data_audit_2026-12-03.md)；[`reports/data_audit.md`](reports/data_audit.md) 是舊版資料的歷史紀錄。

## 2. 資料切分

- 以「近似重複群組」為單位切分，確保 train/val/test 之間沒有相同 group_id。現行 manifest：train 4,629、val 991、test 989（共 6,609 張）。
- 衝突圖（跨類別重複）標記 `label_conflict=1`。
- 切分檔：[`splits/manifest.csv`](splits/manifest.csv)

## 3. 模型與結果

| 模型 | Test Accuracy | 單視角 Macro-F1 | 四視角 TTA Accuracy | 四視角 TTA Macro-F1 | 備註 |
|---|---:|---:|---:|---:|---|
| **DINOv2-S/14 凍結特徵 + Linear Probe（排除衝突圖）** | **0.903** | 0.623 | **0.905** | 0.627 | 依 validation Macro-F1 選為主模型；TTA 小幅提升 |
| 同上，保留衝突圖 | 0.892 | 0.625 | 0.894 | **0.653** | Test TTA Macro-F1 較高，但 validation Macro-F1 較低，不作主模型 |
| **MobileNetV3-L 兩階段微調（既有結果，2026-11-13）** | 0.758 | 0.496 | - | 0.545 | CB-Focal Loss、$1/\sqrt{N}$ 平滑採樣、DINOv2 雙重蒸餾；微調的 TTA 為水平翻轉 |
| MobileNetV3-L 舊版微調基準 | 0.727 | 0.478 | - | 0.461 | CE Loss + 1/N 採樣 |
| 對照：只用影像 metadata（寬、高、大小、格式） | 0.524 | 0.167 | - | - | 顯示資料中來源捷徑依然存在 |
| 對照：只用影像邊框像素 | 0.543 | 0.233 | - | - | 邊框偽影基準 |

- DINOv2 探針使用原圖、水平翻轉、垂直翻轉、旋轉 90 度四種特徵做 TTA 機率平均。排除衝突圖主模型的 Macro-F1 由 0.623 升至 0.627，Accuracy 由 0.903 升至 0.905。
- 主模型依 validation Macro-F1 選擇排除衝突圖版本（val Macro-F1 0.650）。保留衝突圖版本的 test TTA Macro-F1 較高，但不以 test 結果選模型。
- MobileNetV3-L 是 11 月 13 日保存的既有微調結果，非本次重新訓練。CPU 微調實際保存的執行時間約 434 秒；不同硬體和設定會有差異。
- **長尾增強五次重切分比較未見改善**：baseline Macro-F1 為 0.547 ± 0.041，增強版為 0.521 ± 0.066；五次中增強版只在一次勝出。
- **只用 metadata 就有 52.4% 準確率**，顯示資料仍存在來源／尺寸捷徑風險。

### 各類別表現（主模型）

主模型單視角結果中，較高的類別包括 Leaf Scorch（類別 11，F1 0.973）、Common Leaf Spot（類別 9，F1 0.962）、Powdery mildew（類別 4，F1 0.946）。較弱的類別包括：

- Fusarium Wilt（類別 1，F1 0.000）、Macrophomina Crown Rot（類別 2，F1 0.000）、Foliar nematode（類別 14，F1 0.323）、Neopestalotiopsis Leaf Spot（類別 12，F1 0.390）。
- 小類別 test support 只有 2~19 張；上述 per-class 分數波動很大，Fusarium 有 4 張、Macrophomina 僅 2 張 test 圖片。

以上為主模型單視角數字；混淆矩陣：[`reports/confusion_probe.png`](reports/confusion_probe.png)

### 校準與「不確定就拒答」

溫度縮放後，用 max-softmax 加 top-2 margin 設定拒答門檻（在 val 上選，test 僅用於報告）：

- validation 目標 95%：tau=0.58、margin=0；validation 覆蓋率 92.0%、已回答準確率 95.2%；test 覆蓋率 91.3%、已回答準確率 95.7%。
- validation 目標 90%：tau=0.30、margin=0；validation 覆蓋率 99.5%、已回答準確率 90.7%；test 覆蓋率 99.4%、已回答準確率 90.7%。
- 根／冠部相關組別（類別 1、2、5、6、14、15）在 95% 門檻下，test 拒答 36.9%；已回答樣本準確率 63.4%。少數類別的拒答與準確率仍不穩定。
- 風險覆蓋曲線：[`reports/risk_coverage.png`](reports/risk_coverage.png)

## 4. 歷史 red-team 與其他實驗

五次重切分、group-CV、cluster-CV、長尾增強比較與 MobileNetV3 結果來自先前資料版本，未在本次 6,609 張資料上重跑。這些舊結果只供歷史參考，不能與本次固定切分指標直接比較。詳見 [`reports/redteam_core.json`](reports/redteam_core.json) 與 [`reports/aug_resplit.json`](reports/aug_resplit.json)。

本次 DINOv2 結果與資料切分詳見 [`reports/model_results_2026-12-03.md`](reports/model_results_2026-12-03.md)；舊版模型報告 [`reports/model_results_2026-11-20.md`](reports/model_results_2026-11-20.md) 僅供歷史參考。

## 5. 待辦與需要討論

1. 15 類均有影像，但類別 1、2 等小類仍極少；第 7、8、9 類目前各有 126、520、662 張。部分病徵相近，仍需領域專家協助確認標籤並補充田間真圖。
2. 清理小類別：移除非草莓、浮水印、混合疾病的圖片，並請領域專家判定 manifest 標記的跨類別衝突群組。
3. 補強去重（pHash ≤ 10 加 embedding 相似度），然後重新切分。
4. 已加入五次 group-aware 重切分結果；後續仍需在更多 seed 與外部資料上確認穩定性。
5. 已實作縮放、JPEG、灰階等長尾增強，但目前五次重切分沒有提升；第 3、4、11 類仍需多來源影像，並以客戶實拍照片作外部測試集。
6. 確認應用情境（手機田間照片，還是網路品質影像）與成功指標（macro-F1，或特定疾病的 recall）。
7. 網路爬取影像的授權（Plantix、iNaturalist、期刊圖片）要確認後才能用在交付產品。

## 6. 專案結構

```
src/
  audit.py              資料稽核（損毀、重複、跨類重複）
  make_splits.py        群組感知的分層切分
  common.py             共用函式
  extract_features.py   DINOv2 特徵抽取（--flip/--vflip/--rot90 可供 TTA）
  extract_features_aug.py 長尾資料增強特徵抽取
  eval_aug_resplit.py   五次重切分比較增強與 baseline
  train_probe.py        線性探針、多視角 TTA、溫度縮放、拒答門檻
  find_label_issues.py  標籤問題候選與抽查表
  finetune.py           MobileNetV3 兩階段微調
  redteam_core.py       洩漏與重現檢查
  redteam_stress.py     來源壓力測試
splits/manifest.csv     train/val/test 切分
reports/                稽核、基準、red-team 與研究摘要
models/probe_best.joblib  主模型（標準化器、LR、溫度、類別）
reports/model_results_2026-12-03.md 本次成果報告
run.sh                  一鍵跑特徵抽取與探針
```

## 7. 重現方式

資料集不在 repo 中，先自行放置影像。`run.sh` 是 Bash 腳本，且預設只抽原圖與水平翻轉特徵；Windows PowerShell 可直接呼叫虛擬環境 Python。若使用專案預設的 `JHB training dataset/` 路徑，通常不必另外設定環境變數。

```powershell
.\.venv\Scripts\python.exe -m pip install -r requirements.txt

# 若資料集不在預設位置，設定實際資料集路徑
$env:DATA_DIR = "C:\path\to\JHB training dataset"
$env:MANIFEST = "splits\manifest.csv"
$env:OUT_DIR = "."

# 四視角 TTA：特徵抽取後重新訓練／評估探針
.\.venv\Scripts\python.exe src\audit.py
.\.venv\Scripts\python.exe src\make_splits.py
.\.venv\Scripts\python.exe src\extract_features.py
.\.venv\Scripts\python.exe src\extract_features.py --flip
.\.venv\Scripts\python.exe src\extract_features.py --vflip
.\.venv\Scripts\python.exe src\extract_features.py --rot90
.\.venv\Scripts\python.exe src\train_probe.py

# 長尾增強比較（另一項實驗；需要先有 plain 特徵）
.\.venv\Scripts\python.exe src\extract_features_aug.py
.\.venv\Scripts\python.exe src\eval_aug_resplit.py

# 搜尋標籤問題候選
.\.venv\Scripts\python.exe src\find_label_issues.py
```

- `manifest.csv` 內的路徑是相對路徑（`JHB training dataset/<類別>/<檔名>`），程式會把 `JHB training dataset/` 之後的部分對應到 `DATA_DIR` 下。`audit.py` 也可用 `DATA_DIR`、`OUT_DIR` 環境變數設定。
- 若資料、manifest 或切分已變更，請先重新執行 `audit.py`、`make_splits.py`，再重抽全部四種特徵；特徵列順序必須與 manifest 完全一致。確認四個特徵檔皆對應目前 manifest 後，才能跳過抽取直接執行 `train_probe.py`。
- DINOv2 權重第一次使用時可能需要網路下載。裝置自動選擇 cuda 或 cpu；CUDA 路徑尚未完整驗證。
- 為了縮小 repo，未上傳 `models/feats_*.npy`（可由 `run.sh` 重新產生）與 `models/mnv3_best.pt`（非建議模型），也未上傳 `reports/samples/`、`reports/redteam_grids/`（內含資料集影像縮圖）。
