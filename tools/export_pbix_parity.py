# -*- coding: utf-8 -*-
"""M2 对拍数据导出：把 PBIX 内「已物化」的计算列/计算表导出为 CSV，供 core_calc 对拍。

输出目录：_analysis/parity/（不纳入 git，体积较大；随时可重跑再生）
    dim_family_invest.csv   家庭投资（账户×品种）
    dim_invest_info.csv     投资信息（品种池）
    dim_group_coef.csv      家庭投资金额（分组系数）
    px_prices.csv           投资价格数据（含 DAX 列 [收盘价]）
    px_valuation.csv        股指估值
    px_trades.csv           场内投资交易记录
    px_position_log.csv     场内投资持仓日志（含全部 DAX 计算列）
    px_account_daily.csv    家庭投资分析（含全部 DAX 计算列）
"""
import os
import sys

import pandas as pd
from pbixray import PBIXRay

sys.stdout.reconfigure(encoding="utf-8")

ROOT = os.environ.get("GRID_TRADE_ROOT") or os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PBIX = os.path.join(ROOT, "_analysis", "source_copy.pbix")
OUT = os.path.join(ROOT, "_analysis", "parity")
os.makedirs(OUT, exist_ok=True)


def save(df: pd.DataFrame, name: str) -> None:
    p = os.path.join(OUT, name)
    df.to_csv(p, index=False, encoding="utf-8")
    print(f"{name}: {df.shape} -> {os.path.getsize(p) / 1e6:.1f} MB")


def main() -> None:
    x = PBIXRay(PBIX)

    df = x.get_table("家庭投资")
    print("家庭投资 cols:", list(df.columns))
    save(df, "dim_family_invest.csv")

    df = x.get_table("投资信息")
    print("投资信息 cols:", list(df.columns))
    save(df, "dim_invest_info.csv")

    df = x.get_table("家庭投资金额")
    print("家庭投资金额 cols:", list(df.columns))
    save(df, "dim_group_coef.csv")

    df = x.get_table("投资价格数据")
    keep = [c for c in ["投资索引", "编码", "日期", "收盘价", "最新价", "开盘价", "最高价", "最低价", "涨跌幅", "昨收"] if c in df.columns]
    df = df[keep].copy()
    for c in ("日期",):
        df[c] = pd.to_datetime(df[c]).dt.strftime("%Y-%m-%d")
    save(df, "px_prices.csv")

    df = x.get_table("股指估值")
    if "日期" in df.columns:
        df["日期"] = pd.to_datetime(df["日期"]).dt.strftime("%Y-%m-%d")
    save(df, "px_valuation.csv")

    df = x.get_table("场内投资交易记录")
    print("场内投资交易记录 cols:", list(df.columns))
    if "日期" in df.columns:
        df["日期"] = pd.to_datetime(df["日期"]).dt.strftime("%Y-%m-%d")
    save(df, "px_trades.csv")

    df = x.get_table("场内投资持仓日志")
    if "日期" in df.columns:
        df["日期"] = pd.to_datetime(df["日期"]).dt.strftime("%Y-%m-%d")
    if "上一不持仓日期" in df.columns:
        df["上一不持仓日期"] = pd.to_datetime(df["上一不持仓日期"]).dt.strftime("%Y-%m-%d")
    save(df, "px_position_log.csv")

    df = x.get_table("家庭投资分析")
    for c in ("统计日期", "业务日期", "上一统计日期"):
        if c in df.columns:
            df[c] = pd.to_datetime(df[c]).dt.strftime("%Y-%m-%d")
    save(df, "px_account_daily.csv")


if __name__ == "__main__":
    main()