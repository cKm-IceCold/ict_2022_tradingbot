//+------------------------------------------------------------------+
//|                                            MarketStructure.mqh   |
//|                         ICT 2022 Trading Bot - Market Structure   |
//|                    Break of Structure (BOS) & Change of Character |
//+------------------------------------------------------------------+
#ifndef MARKET_STRUCTURE_MQH
#define MARKET_STRUCTURE_MQH

//--- Bias enumeration
enum ENUM_MARKET_BIAS
{
   BIAS_BULLISH,      // Higher highs & higher lows
   BIAS_BEARISH,      // Lower highs & lower lows
   BIAS_NEUTRAL       // No clear structure
};

//--- Structure break type
enum ENUM_STRUCTURE_BREAK
{
   BREAK_NONE,        // No break detected
   BREAK_BOS,         // Break of Structure (continuation)
   BREAK_CHOCH        // Change of Character (reversal)
};

//--- Swing point structure
struct SwingPoint
{
   double   price;
   datetime time;
   int      bar_index;
   bool     is_high;    // true = swing high, false = swing low
};

//+------------------------------------------------------------------+
//| Market Structure Analysis Class                                   |
//+------------------------------------------------------------------+
class CMarketStructure
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   int               m_swing_lookback;    // Bars to confirm swing
   
   SwingPoint        m_swing_highs[];     // Recent swing highs
   SwingPoint        m_swing_lows[];      // Recent swing lows
   int               m_max_swings;        // Max swings to store
   
   ENUM_MARKET_BIAS  m_current_bias;
   ENUM_STRUCTURE_BREAK m_last_break;
   double            m_last_bos_level;
   
   //--- Internal methods
   bool              IsSwingHigh(int bar, const double &high[], int lookback);
   bool              IsSwingLow(int bar, const double &low[], int lookback);
   void              AddSwingHigh(double price, datetime time, int bar);
   void              AddSwingLow(double price, datetime time, int bar);

public:
                     CMarketStructure();
                    ~CMarketStructure();
   
   //--- Initialization
   void              Init(string symbol, ENUM_TIMEFRAMES tf, int swing_lookback = 5, int max_swings = 20);
   
   //--- Analysis
   void              Update();
   ENUM_MARKET_BIAS  GetBias()           { return m_current_bias; }
   ENUM_STRUCTURE_BREAK GetLastBreak()   { return m_last_break; }
   double            GetLastBOSLevel()   { return m_last_bos_level; }
   
   //--- Swing points access
   int               GetSwingHighCount() { return ArraySize(m_swing_highs); }
   int               GetSwingLowCount()  { return ArraySize(m_swing_lows); }
   SwingPoint        GetSwingHigh(int index);
   SwingPoint        GetSwingLow(int index);
   double            GetLastSwingHigh();
   double            GetLastSwingLow();
   
   //--- Utility
   string            BiasToString();
   string            BreakToString();
};

//+------------------------------------------------------------------+
//| Constructor                                                       |
//+------------------------------------------------------------------+
CMarketStructure::CMarketStructure()
{
   m_symbol = "";
   m_timeframe = PERIOD_H1;
   m_swing_lookback = 5;
   m_max_swings = 20;
   m_current_bias = BIAS_NEUTRAL;
   m_last_break = BREAK_NONE;
   m_last_bos_level = 0;
}

//+------------------------------------------------------------------+
//| Destructor                                                        |
//+------------------------------------------------------------------+
CMarketStructure::~CMarketStructure() {}

//+------------------------------------------------------------------+
//| Initialize                                                        |
//+------------------------------------------------------------------+
void CMarketStructure::Init(string symbol, ENUM_TIMEFRAMES tf, int swing_lookback, int max_swings)
{
   m_symbol = symbol;
   m_timeframe = tf;
   m_swing_lookback = swing_lookback;
   m_max_swings = max_swings;
   ArrayResize(m_swing_highs, 0);
   ArrayResize(m_swing_lows, 0);
}

//+------------------------------------------------------------------+
//| Check if bar is a swing high                                      |
//+------------------------------------------------------------------+
bool CMarketStructure::IsSwingHigh(int bar, const double &high[], int lookback)
{
   double bar_high = high[bar];
   for(int i = 1; i <= lookback; i++)
   {
      if(bar + i >= ArraySize(high) || bar - i < 0)
         return false;
      if(high[bar - i] >= bar_high || high[bar + i] >= bar_high)
         return false;
   }
   return true;
}

//+------------------------------------------------------------------+
//| Check if bar is a swing low                                       |
//+------------------------------------------------------------------+
bool CMarketStructure::IsSwingLow(int bar, const double &low[], int lookback)
{
   double bar_low = low[bar];
   for(int i = 1; i <= lookback; i++)
   {
      if(bar + i >= ArraySize(low) || bar - i < 0)
         return false;
      if(low[bar - i] <= bar_low || low[bar + i] <= bar_low)
         return false;
   }
   return true;
}

//+------------------------------------------------------------------+
//| Add swing high to array                                           |
//+------------------------------------------------------------------+
void CMarketStructure::AddSwingHigh(double price, datetime time, int bar)
{
   int size = ArraySize(m_swing_highs);
   // Check if this swing already exists
   if(size > 0 && m_swing_highs[size-1].bar_index == bar)
      return;
      
   ArrayResize(m_swing_highs, size + 1);
   m_swing_highs[size].price = price;
   m_swing_highs[size].time = time;
   m_swing_highs[size].bar_index = bar;
   m_swing_highs[size].is_high = true;
   
   // Trim old swings
   if(ArraySize(m_swing_highs) > m_max_swings)
   {
      for(int i = 0; i < ArraySize(m_swing_highs) - 1; i++)
         m_swing_highs[i] = m_swing_highs[i + 1];
      ArrayResize(m_swing_highs, m_max_swings);
   }
}

//+------------------------------------------------------------------+
//| Add swing low to array                                            |
//+------------------------------------------------------------------+
void CMarketStructure::AddSwingLow(double price, datetime time, int bar)
{
   int size = ArraySize(m_swing_lows);
   if(size > 0 && m_swing_lows[size-1].bar_index == bar)
      return;
      
   ArrayResize(m_swing_lows, size + 1);
   m_swing_lows[size].price = price;
   m_swing_lows[size].time = time;
   m_swing_lows[size].bar_index = bar;
   m_swing_lows[size].is_high = false;
   
   if(ArraySize(m_swing_lows) > m_max_swings)
   {
      for(int i = 0; i < ArraySize(m_swing_lows) - 1; i++)
         m_swing_lows[i] = m_swing_lows[i + 1];
      ArrayResize(m_swing_lows, m_max_swings);
   }
}

//+------------------------------------------------------------------+
//| Update market structure analysis                                  |
//+------------------------------------------------------------------+
void CMarketStructure::Update()
{
   int bars_needed = 200;
   double high[], low[], close_arr[];
   datetime time[];
   
   ArraySetAsSeries(high, true);
   ArraySetAsSeries(low, true);
   ArraySetAsSeries(close_arr, true);
   ArraySetAsSeries(time, true);
   
   if(CopyHigh(m_symbol, m_timeframe, 0, bars_needed, high) < bars_needed) return;
   if(CopyLow(m_symbol, m_timeframe, 0, bars_needed, low) < bars_needed) return;
   if(CopyClose(m_symbol, m_timeframe, 0, bars_needed, close_arr) < bars_needed) return;
   if(CopyTime(m_symbol, m_timeframe, 0, bars_needed, time) < bars_needed) return;
   
   //--- Clear previous swings and rebuild
   ArrayResize(m_swing_highs, 0);
   ArrayResize(m_swing_lows, 0);
   
   //--- Find swing points (skip the edges where lookback can't be applied)
   for(int i = bars_needed - m_swing_lookback - 1; i >= m_swing_lookback; i--)
   {
      if(IsSwingHigh(i, high, m_swing_lookback))
         AddSwingHigh(high[i], time[i], i);
      if(IsSwingLow(i, low, m_swing_lookback))
         AddSwingLow(low[i], time[i], i);
   }
   
   //--- Determine bias from swing structure
   int sh_count = ArraySize(m_swing_highs);
   int sl_count = ArraySize(m_swing_lows);
   
   if(sh_count < 2 || sl_count < 2)
   {
      m_current_bias = BIAS_NEUTRAL;
      m_last_break = BREAK_NONE;
      return;
   }
   
   //--- Get the last two swing highs and lows
   SwingPoint sh1 = m_swing_highs[sh_count - 1]; // Most recent
   SwingPoint sh2 = m_swing_highs[sh_count - 2]; // Previous
   SwingPoint sl1 = m_swing_lows[sl_count - 1];
   SwingPoint sl2 = m_swing_lows[sl_count - 2];
   
   //--- Previous bias tracking for CHoCH detection
   ENUM_MARKET_BIAS prev_bias = m_current_bias;
   
   //--- Bullish structure: HH + HL
   bool higher_high = sh1.price > sh2.price;
   bool higher_low  = sl1.price > sl2.price;
   
   //--- Bearish structure: LH + LL
   bool lower_high = sh1.price < sh2.price;
   bool lower_low  = sl1.price < sl2.price;
   
   //--- Check current close for BOS
   double current_close = close_arr[0];
   
   if(higher_high && higher_low)
   {
      m_current_bias = BIAS_BULLISH;
      //--- BOS bullish = price breaks above previous swing high
      if(current_close > sh2.price)
      {
         m_last_bos_level = sh2.price;
         m_last_break = (prev_bias == BIAS_BEARISH) ? BREAK_CHOCH : BREAK_BOS;
      }
   }
   else if(lower_high && lower_low)
   {
      m_current_bias = BIAS_BEARISH;
      //--- BOS bearish = price breaks below previous swing low
      if(current_close < sl2.price)
      {
         m_last_bos_level = sl2.price;
         m_last_break = (prev_bias == BIAS_BULLISH) ? BREAK_CHOCH : BREAK_BOS;
      }
   }
   else
   {
      m_current_bias = BIAS_NEUTRAL;
      m_last_break = BREAK_NONE;
   }
}

//+------------------------------------------------------------------+
//| Get swing high by index                                           |
//+------------------------------------------------------------------+
SwingPoint CMarketStructure::GetSwingHigh(int index)
{
   SwingPoint empty;
   ZeroMemory(empty);
   if(index < 0 || index >= ArraySize(m_swing_highs))
      return empty;
   return m_swing_highs[index];
}

//+------------------------------------------------------------------+
//| Get swing low by index                                            |
//+------------------------------------------------------------------+
SwingPoint CMarketStructure::GetSwingLow(int index)
{
   SwingPoint empty;
   ZeroMemory(empty);
   if(index < 0 || index >= ArraySize(m_swing_lows))
      return empty;
   return m_swing_lows[index];
}

//+------------------------------------------------------------------+
//| Get most recent swing high price                                  |
//+------------------------------------------------------------------+
double CMarketStructure::GetLastSwingHigh()
{
   int size = ArraySize(m_swing_highs);
   if(size == 0) return 0;
   return m_swing_highs[size - 1].price;
}

//+------------------------------------------------------------------+
//| Get most recent swing low price                                   |
//+------------------------------------------------------------------+
double CMarketStructure::GetLastSwingLow()
{
   int size = ArraySize(m_swing_lows);
   if(size == 0) return 0;
   return m_swing_lows[size - 1].price;
}

//+------------------------------------------------------------------+
//| Bias to string                                                    |
//+------------------------------------------------------------------+
string CMarketStructure::BiasToString()
{
   switch(m_current_bias)
   {
      case BIAS_BULLISH: return "BULLISH";
      case BIAS_BEARISH: return "BEARISH";
      default:           return "NEUTRAL";
   }
}

//+------------------------------------------------------------------+
//| Break type to string                                              |
//+------------------------------------------------------------------+
string CMarketStructure::BreakToString()
{
   switch(m_last_break)
   {
      case BREAK_BOS:   return "BOS";
      case BREAK_CHOCH: return "CHoCH";
      default:          return "NONE";
   }
}

#endif // MARKET_STRUCTURE_MQH
