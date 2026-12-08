"""デモ用の合成データ（架空の EC ショップの注文）を作る。乱数は固定なので何度作っても同じになる。

わざと入れてある落とし穴（文脈がないとエージェントが間違えやすいところ）:
- ordered_at は UTC。月の区切りは JST で数える決まり（UTC のまま数えると月末の夜の注文が前月に入る）
- amount は税込み。売上は税抜き（amount - tax_amount）で数える
- status に cancelled と refunded がある。売上に入れるのは completed だけ
- is_test が true の行は社内のテスト注文。売上から外す
"""
import csv
import random
from datetime import datetime, timedelta, timezone

random.seed(20261208)
UTC = timezone.utc
start = datetime(2026, 9, 1, tzinfo=UTC)
end = datetime(2026, 12, 1, tzinfo=UTC)

rows = []
n = 6000
for i in range(n):
    t = start + timedelta(seconds=random.randrange(int((end - start).total_seconds())))
    # JST の夜（UTC 12:00〜15:00）に注文が集まるようにして、月の区切りの差を見えやすくする
    if random.random() < 0.35:
        t = t.replace(hour=random.choice([12, 13, 14]), minute=random.randrange(60))
    net = random.choice([980, 1980, 2980, 4980, 9800, 19800])
    tax = net // 10
    status = random.choices(["completed", "cancelled", "refunded"], [0.86, 0.08, 0.06])[0]
    is_test = random.random() < 0.03
    if is_test:
        net, tax = 99800, 9980  # テスト注文は高額にしておく（混ざると目立つ）
    rows.append({
        "order_id": f"O{i+1:06d}",
        "ordered_at": t.strftime("%Y-%m-%d %H:%M:%S"),
        "customer_id": f"C{random.randrange(1, 1200):05d}",
        "status": status,
        "amount": net + tax,
        "tax_amount": tax,
        "is_test": str(is_test).lower(),
    })

# 月末の夜（JST では翌月 1 日）のまとまった注文
for j in range(40):
    t = datetime(2026, 10, 31, 15, 0, tzinfo=UTC) + timedelta(minutes=random.randrange(0, 9 * 60))
    rows.append({
        "order_id": f"O{n+j+1:06d}", "ordered_at": t.strftime("%Y-%m-%d %H:%M:%S"),
        "customer_id": f"C{random.randrange(1, 1200):05d}", "status": "completed",
        "amount": 19800 + 1980, "tax_amount": 1980, "is_test": "false",
    })

rows.sort(key=lambda r: r["ordered_at"])
with open("data/orders.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)
print(f"wrote {len(rows)} rows")
