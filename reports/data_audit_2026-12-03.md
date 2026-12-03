# JHB 草莓病害資料稽核與切分

日期：2026-12-03

## 摘要

本次從 `JHB training dataset/` 重新掃描影像，重新建立近似重複群組與 train/validation/test 切分，並以此切分重新抽取 DINOv2 特徵與訓練線性探針。

- 影像：6,609 張，涵蓋 15 類；PIL 解碼失敗：0 張。
- 切分：train 4,629、validation 991、test 989。
- 跨類別近似重複：60 個群組、159 張，均在 train 並標記 `label_conflict=1`；validation/test 不含衝突影像。
- 近似重複群組不跨 train/validation/test，切分由 `src/make_splits.py` 的斷言檢查。
- 類別極度不平衡：Leaf Scorch（11）2,589 張，Macrophomina Crown Rot（2）14 張，約 185:1。

完整逐圖清單、重複群組、各類統計與切分分布分別見 `image_table.csv`、`dup_groups.csv`、`per_class.csv`、`split_counts.csv`。

## 類別統計

| ID | 類別 | 圖片數 | 獨立群組 | 重複群組內圖片 | 跨類衝突圖片 |
|---:|---|---:|---:|---:|---:|
| 1 | Fusarium Wilt | 30 | 30 | 9 | 9 |
| 2 | Macrophomina Crown Rot | 14 | 14 | 8 | 8 |
| 3 | Gray Mold | 953 | 470 | 952 | 8 |
| 4 | Powdery mildew | 1,067 | 664 | 804 | 1 |
| 5 | Phytophthora Crown rot | 65 | 63 | 15 | 11 |
| 6 | Verticillium Wilt | 129 | 82 | 81 | 17 |
| 7 | Anthracnose Leaf Spot | 126 | 102 | 43 | 1 |
| 8 | Angular Leaf Spot | 520 | 361 | 310 | 13 |
| 9 | Common Leaf Spot | 662 | 526 | 256 | 17 |
| 10 | Gnomonia leaf blotch | 68 | 43 | 51 | 21 |
| 11 | Leaf Scorch | 2,589 | 1,478 | 2,218 | 0 |
| 12 | Neopestalotiopsis Leaf Spot | 91 | 89 | 15 | 11 |
| 13 | Rhizopus Fruit Rot | 87 | 82 | 14 | 4 |
| 14 | Foliar nematode | 130 | 130 | 27 | 27 |
| 15 | Northern Root-Knot Nematode | 78 | 78 | 11 | 11 |

「重複群組內圖片」包含完全重複及 pHash、dHash 距離皆不大於 6 的近似重複；它不是應直接刪除的圖片數。稽核共找到 2,161 個完全重複群組、2,345 個多圖重複群組及 60 個跨類別群組。

## 切分與標籤衝突

| Split | 圖片數 |
|---|---:|
| Train | 4,629 |
| Validation | 991 |
| Test | 989 |

切分以群組為單位，確保同組影像不會分散到不同 split。60 個跨類別群組的 159 張圖片保留在 train 並標記為衝突；探針比較保留衝突與排除衝突兩種訓練版本，並只依 validation Macro-F1 選擇報告主模型。

## 限制

- 類別嚴重不平衡；少數類 test support 很小，例如類別 2 僅 2 張、類別 1 僅 4 張，單次 per-class 指標不穩定。
- 近重複偵測使用 pHash 與 dHash 門檻；不同裁切、構圖或截圖仍可能漏檢，也可能將相似但不同的圖片合併。
- 圖片主要為網路蒐集，尚無獨立田間或客戶影像測試集。資料可能包含來源、尺寸、文字與版面捷徑；本次 metadata-only 對照 test Accuracy 為 0.524，仍顯示來源捷徑風險。
- 本次僅檢查檔案可否解碼，未逐張人工審核疾病標籤、非草莓影像、浮水印或授權。

模型指標與評估細節見 `model_results_2026-12-03.md` 及 `probe_results.json`。
