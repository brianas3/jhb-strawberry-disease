# 草莓病害分類模型成果報告

日期：2026-12-03

## 摘要

本次重新稽核目前資料夾並重做群組感知切分，共使用 6,609 張影像、15 類：train 4,629、validation 991、test 989。使用 DINOv2-S/14 凍結特徵及四視角 TTA 重新訓練、評估線性探針。依 validation Macro-F1 選出的主模型為排除 train 衝突標籤圖片的版本。其單視角 test Accuracy 為 0.903、Macro-F1 為 0.623；四視角 TTA Accuracy 為 0.905、Macro-F1 為 0.627。

這是單一群組切分的研究原型結果，不代表田間泛化能力。類別不平衡、少數類測試樣本稀少、來源捷徑與尚未人工審核的標籤都會影響結果。

## 1. 資料與評估設定

- 影像：6,609 張，15 類；稽核未發現 PIL 無法解碼的影像。
- Split：train 4,629、validation 991、test 989；以近似重複群組切分，沒有 group 跨 split。
- 衝突標籤：60 個跨類群組、159 張影像，全部保留在 train 並標記；validation/test 無衝突影像。
- Backbone：`facebook/dinov2-small`，凍結特徵 768 維（CLS 與 patch 平均特徵串接）。
- 分類器：標準化後的 class-balanced Logistic Regression；依 validation Macro-F1 搜尋 C。
- TTA：平均原圖、水平翻轉、垂直翻轉、旋轉 90 度四種特徵視角的預測機率。
- 兩種訓練版本：保留 train 衝突標籤 (`with_conflicts`)；排除 train 衝突標籤 (`drop_conflicts`)。主模型依 validation Macro-F1 選擇，非依 test 指標挑選。

## 2. 固定 test split 結果

| 訓練版本 | C | Validation Macro-F1 | Test Accuracy | 單視角 Macro-F1 | 四視角 TTA Accuracy | 四視角 TTA Macro-F1 |
|---|---:|---:|---:|---:|---:|---:|
| 保留衝突圖片 | 0.01 | 0.615 | 0.892 | 0.625 | 0.894 | **0.653** |
| 排除衝突圖片（依 validation 選出的主模型） | 0.03 | **0.650** | **0.903** | 0.623 | **0.905** | 0.627 |

保留衝突版本在 test TTA Macro-F1 較高，但它的 validation Macro-F1 較低，所以不作主模型。排除衝突的主模型使用 TTA 後 Macro-F1 約增加 0.004、Accuracy 約增加 0.002。主模型單視角 Macro-F1 的分層 bootstrap 95% 區間為 0.579–0.661；此區間不代表切分間變異。

| 對照 | Test Accuracy | Test Macro-F1 |
|---|---:|---:|
| 只用影像 metadata（寬、高、比例、檔案大小、格式） | 0.524 | 0.167 |
| 只用邊框像素 | 0.543 | 0.233 |

Metadata-only 結果顯示資料可能含有來源或尺寸捷徑，不能只依賴隨機切分分數推論田間表現。

### 類別表現（主模型、單視角）

- 較高：Leaf Scorch（11，F1 0.973，support 388）、Common Leaf Spot（9，0.962，102）、Powdery mildew（4，0.946，160）、Angular Leaf Spot（8，0.928，77）。
- 較低：Fusarium Wilt（1，F1 0.000，support 4）、Macrophomina Crown Rot（2，0.000，2）、Foliar nematode（14，0.323，19）、Neopestalotiopsis Leaf Spot（12，0.390，13）。
- 類別 1、2 的 test support 僅 4 與 2 張；這些 per-class 分數高度不穩定。

混淆矩陣：`confusion_probe.png`。

## 3. 拒答校準與風險覆蓋

門檻在 validation 上以 max-softmax 選擇，test 僅用於報告：

- Validation 目標 95%：主模型 tau=0.58、margin=0；validation 覆蓋率 92.0%、已回答準確率 95.2%；test 覆蓋率 91.3%、已回答準確率 95.7%。
- Validation 目標 90%：tau=0.30、margin=0；validation 覆蓋率 99.5%、已回答準確率 90.7%；test 覆蓋率 99.4%、已回答準確率 90.7%。
- 以類別 1、2、5、6、14、15 作為根／冠部相關組別時，95% 目標設定在 test 拒答 36.9%；已回答樣本準確率 63.4%。小類別結果仍受樣本數限制。

風險覆蓋曲線：`risk_coverage.png`。

## 4. 限制與歷史結果

1. 這次更新的是 DINOv2 凍結特徵線性探針；沒有重新訓練 MobileNetV3。
2. 五次重切分增強比較、red-team/group-CV 與 MobileNetV3 指標來自先前資料版本，未在本次 6,609 張資料上重跑，不應與本次固定切分結果直接合併解讀。
3. 近重複分組可降低資料洩漏，但無法保證找到不同裁切或畫面中同源圖片。
4. 尚無獨立田間測試集，資料來源及標籤也未經完整人工確認；模型不適合宣稱可直接用於田間診斷。

## 5. 更新產物

- `probe_results.json`：兩種訓練版本、各類指標、校準與對照結果。
- `../models/probe_best.joblib`：依 validation Macro-F1 選出的主模型。
- `../splits/manifest.csv`：本次固定切分。
- `data_audit_2026-12-03.md`：資料稽核與切分摘要。
- `confusion_probe.png`、`risk_coverage.png`：評估圖。
