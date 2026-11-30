# DINOv2 Clean 訓練成果

| 項目 | 結果 |
| --- | ---: |
| 原始資料 | 6,644 張 |
| 清理後 | 4,358 張 |
| Train | 3,051 |
| Validation | 655 |
| Test | 652 |
| 模型 | DINOv2-small + Linear Probe |
| Best C | 0.03 |
| Test Accuracy | 88.96% |
| Test Macro-F1 | 0.6055 |
| TTA Macro-F1 | 0.6105 |

資料切分使用 [manifest_clean.csv](../splits/manifest_clean.csv)。評估報告將主模型標為 `with_conflicts`，而 Clean manifest 的所有 `label_conflict` 欄位均為 0。

Clean 與先前的 DINOv2 v2 實驗使用不同的資料切分及測試樣本，指標不可直接作為公平比較。

pHash 找出的相似圖片候選尚待人工確認。少數類別的測試樣本不足，例如 Macrophomina Crown Rot 僅 1 張、Fusarium Wilt 僅 3 張，逐類指標容易受單張圖片影響。詳見 [切分統計](../reports/clean_split/split_counts.csv)及 [pHash 審查清單](../reports/clean_split/phash_review.csv)。
