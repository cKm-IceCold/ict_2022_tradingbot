# ICT 2022 Trading Bot — MetaTrader 5

A semi-automated Expert Advisor implementing the **ICT 2022 Sweep → Break → Entry** model with **Telegram alerts**.

**Pairs**: GBPUSD, XAUUSD only  
**Timeframes**: H1 (bias) → M5 (entry)  
**Risk**: 1% per trade

---

## Strategy Logic

```
HTF (H1): Determine Bias → Identify Key Levels (FVGs) → Map Liquidity Pools
                                    ↓
         Price taps HTF FVG Key Level → Is price in correct zone?
                    (Buy in Discount / Sell in Premium)
                                    ↓
LTF (M5):  1. SWEEP  — Liquidity pool is swept (wick beyond, close back)
            2. BREAK  — Displacement candle (strong move, creates FVG)
            3. ENTRY  — Price at Breaker Block + FVG or Order Block
                                    ↓
                    🔔 Telegram Alert with Entry/SL/TP/Lots
```

**Kill Zones Only**: Signals generate only during London Open (02:00–05:00 EST), New York (07:00–10:00 EST), or London Close (10:00–12:00 EST).

---

## Installation

### 1. Copy Files to MT5

Copy the entire project folder to your MT5 Experts directory:

```
[MT5 Data Folder]\MQL5\Experts\ICT_Trading_Bot\
├── ICT_2022_Bot.mq5
└── Include\
    ├── MarketStructure.mqh
    ├── FairValueGaps.mqh
    ├── OrderBlocks.mqh
    ├── LiquiditySweep.mqh
    ├── KillZones.mqh
    ├── PremiumDiscount.mqh
    ├── Displacement.mqh
    ├── RiskManager.mqh
    └── TelegramAlert.mqh
```

> **Finding your MT5 Data Folder**: In MT5, go to `File → Open Data Folder`. This opens the folder in Explorer. Navigate to `MQL5\Experts\`.

### 2. Compile the EA

1. Open **MetaEditor** (press F4 in MT5)
2. Go to `File → Open` and select `ICT_2022_Bot.mq5`
3. Press **F7** (Compile)
4. Verify: **0 errors, 0 warnings**

### 3. Setup Telegram Alerts

1. Open Telegram and search for **@BotFather**
2. Send `/newbot` and follow the prompts
3. Copy the **Bot Token** (looks like `123456:ABC-DEF1234ghIkl-zyx57W2v1u123ew11`)
4. Send a message to your bot, then visit `https://api.telegram.org/bot<TOKEN>/getUpdates` to find your **Chat ID**

### 4. Allow WebRequest in MT5

**This is required for Telegram to work:**

1. In MT5: `Tools → Options → Expert Advisors`
2. Check ✅ **Allow WebRequest for listed URL**
3. Add: `https://api.telegram.org`
4. Click OK

### 5. Attach EA to Chart

1. Open a **GBPUSD** or **XAUUSD** chart (M5 timeframe recommended)
2. Drag `ICT_2022_Bot` from the Navigator onto the chart
3. In the **Inputs** tab, fill in:
   - `Telegram Bot Token` — your bot token
   - `Telegram Chat ID` — your chat ID
   - Adjust GMT offset to match your broker
4. Ensure **Allow Algo Trading** is enabled (green icon in toolbar)

---

## Input Parameters

| Parameter | Default | Description |
|-----------|---------|-------------|
| `TelegramBotToken` | — | Bot token from @BotFather |
| `TelegramChatID` | — | Your Telegram chat ID |
| `HTF Timeframe` | H1 | Higher timeframe for bias & key levels |
| `LTF Timeframe` | M5 | Lower timeframe for entry |
| `Risk Percent` | 1.0 | Risk per trade as % of balance |
| `Max Lot` | 10.0 | Maximum lot size cap |
| `Max Spread Pts` | 30 | Skip signals if spread exceeds this |
| `GMT Offset` | 2 | Your broker's GMT offset |
| `London KZ Start/End` | 2–5 | London session (EST hours) |
| `NY KZ Start/End` | 7–10 | New York session (EST hours) |
| `London Close Start/End` | 10–12 | London Close (EST hours) |
| `Swing Lookback` | 5 | Bars for swing point detection |
| `ATR Multiplier` | 1.5 | Displacement strength threshold |
| `Equal HL Tolerance` | 30 | Points tolerance for equal highs/lows |
| `Cooldown Bars` | 20 | Min bars between alerts (LTF) |

---

## Chart Display

When running, the EA shows a real-time dashboard on the chart:

```
═══════ ICT 2022 BOT ═══════
Symbol: GBPUSD | Bid: 1.26543
Spread: 12 pts
───────────────────────────
Kill Zone: New York
EST Hour: 8
───────────────────────────
HTF (H1):
  Bias: BULLISH
  Structure: BOS
  Zone: DISCOUNT (Buy Zone)
  Unfilled FVGs: 4
  Key Level Tapped: YES
───────────────────────────
LTF (M5):
  Bias: BULLISH
  Active OBs: 3
  Unfilled FVGs: 7
  Recent Sweeps: 1
───────────────────────────
Risk: 1.0% | Balance: 10000.00
Cooldown: 15/20 bars
═══════════════════════════
```

---

## Telegram Alert Example

```
🟢 ICT TRADE SIGNAL 🟢

📊 GBPUSD | BUY (Long)
━━━━━━━━━━━━━━━━━━
🎯 Entry: 1.26543
🛡 Stop Loss: 1.26380 (16.3 pips)
💰 Take Profit: 1.27032 (48.9 pips)
📏 Lot Size: 0.62
📊 R:R = 1:3.0
━━━━━━━━━━━━━━━━━━
🕐 Kill Zone: New York
🔗 Confluence: Breaker Block + FVG | HTF: BULLISH | Zone: DISCOUNT
━━━━━━━━━━━━━━━━━━
📅 2026.02.25 09:35

⚠️ Semi-Auto: Verify and place manually
```

---

## File Structure

| File | Purpose |
|------|---------|
| `ICT_2022_Bot.mq5` | Main EA — orchestrates all modules |
| `MarketStructure.mqh` | BOS/CHoCH detection via swing analysis |
| `FairValueGaps.mqh` | FVG detection, fill tracking, key levels |
| `OrderBlocks.mqh` | Bullish/Bearish OBs + Breaker Blocks |
| `LiquiditySweep.mqh` | BSL/SSL pools, equal highs/lows, sweeps |
| `KillZones.mqh` | London/NY/London Close session times |
| `PremiumDiscount.mqh` | Premium/Discount zone calculation |
| `Displacement.mqh` | Strong candle detection via ATR |
| `RiskManager.mqh` | 1% risk lot sizing |
| `TelegramAlert.mqh` | Telegram Bot API notifications |

---

## ⚠️ Disclaimer

This EA is for **educational purposes**. Always test on a **demo account** before using real capital. Trading involves risk of loss. Past performance does not guarantee future results.
