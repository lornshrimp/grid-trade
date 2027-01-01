# tools/migration_data

PBIX 资产导出目录（`dim_instruments.csv` / `dim_group_coefs.csv` / `family_events.csv`），供「数据管理 → 高级 / 可选：旧数据迁移」使用。

**本目录下的 `*.csv` 不入库**（见根目录 `.gitignore`）：内容是从作者自己的 PBIX 导出的品种清单、投资分组系数与家庭事件，属个人数据。

需要重做 PBIX 历史迁移时，用自己的 PBIX 重新导出到这里：

```powershell
_analysis\venv\Scripts\python.exe tools\export_pbix_assets.py --pbix <你的 .pbix 路径> --out tools\migration_data
```

导出脚本与格式见 `tools/export_pbix_assets.py`；`MigrationService.run(excelDir:, migrationDataDir:)` 幂等，可重复执行。
