# DINOv2 v2 訓練成果

| 項目 | 結果 |
| --- | --- |
| 模型 | DINOv2-small + Linear Probe |
| 資料集 | 6,644 張圖片，15 個病害類別 |
| 主模型 | `drop_conflicts` |
| Test Accuracy | 83.01% |
| Test Macro-F1 | 0.5776 |
| TTA Macro-F1 | 0.6224 |
| 訓練使用的 manifest | `manifest_A.csv` |

`manifest_A.csv` 的 6,644 筆圖片記錄與原圖、水平翻轉特徵檔的列數一致。測試集共 471 筆，15 類的樣本數逐類吻合訓練報告。特徵檔未記錄逐列對應的圖片路徑，因此圖片順序尚未驗證。

資料集中仍有重複圖片。若重複圖片分布於訓練集與測試集，測試結果可能因資料洩漏而偏高。
