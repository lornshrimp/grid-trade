# -*- coding: utf-8 -*-
"""从既有 PBIX 导出一次性迁移资产（只读 PBIX，不触碰“家庭财务”目录）。

用法（在项目根目录）：
    _analysis\\venv\\Scripts\\python.exe tools\\export_pbix_assets.py ^
        --pbix _analysis\\source_copy.pbix --out tools\\migration_data

产出（UTF-8-SIG CSV，首行表头）：
    dim_instruments.csv   ← 投资信息（品种池：编码/名称/投资类型/投资方式/对应指数/指数编码/参考比例/是否投资/投资分组）
    dim_group_coefs.csv   ← 家庭投资金额（投资分组/投资系数）
    family_events.csv     ← 家庭投资事件

说明：交易流水、家庭投资网格历史、股指估值不从这里导出——
  - 交易流水、网格历史来自《家庭资产数据.xlsx》（原始录入源，含“委托方向”）；
  - 股指估值来自《家庭投资数据.xlsx》→ 股指估值数据（PBIX 中“低估比例”列为空）。
"""
import argparse
import os
import sys

import pandas as pd

sys.stdout.reconfigure(encoding="utf-8")


def export_table(x, table, columns, out_path):
    df = x.get_table(table)
    missing = [c for c in columns if c not in df.columns]
    if missing:
        raise SystemExit(f"表 {table} 缺少列：{missing}；实际列：{list(df.columns)}")
    df = df[columns].copy()
    df.to_csv(out_path, index=False, encoding="utf-8-sig")
    print(f"  {os.path.basename(out_path)} <- {table}: {len(df)} 行, {len(columns)} 列")
    return len(df)


def main():
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ap = argparse.ArgumentParser()
    ap.add_argument("--pbix", default=os.path.join(here, "_analysis", "source_copy.pbix"))
    ap.add_argument("--out", default=os.path.join(here, "tools", "migration_data"))
    args = ap.parse_args()
    if not os.path.exists(args.pbix):
        raise SystemExit(f"找不到 PBIX：{args.pbix}（请先把只读副本复制到 _analysis/source_copy.pbix）")
    os.makedirs(args.out, exist_ok=True)

    from pbixray import PBIXRay

    x = PBIXRay(args.pbix)
    print("导出 PBIX 迁移资产 ->", args.out)
    n1 = export_table(
        x, "投资信息",
        ["编码", "名称", "投资类型", "投资方式", "对应指数", "指数编码", "参考比例", "是否投资", "投资分组"],
        os.path.join(args.out, "dim_instruments.csv"),
    )
    n2 = export_table(x, "家庭投资金额", ["投资分组", "投资系数"], os.path.join(args.out, "dim_group_coefs.csv"))
    n3 = export_table(
        x, "家庭投资事件", ["日期", "事件", "详细信息", "投资类型", "投资名称", "影响金额"],
        os.path.join(args.out, "family_events.csv"),
    )
    print(f"完成：instruments={n1}, group_coefs={n2}, events={n3}")


if __name__ == "__main__":
    main()