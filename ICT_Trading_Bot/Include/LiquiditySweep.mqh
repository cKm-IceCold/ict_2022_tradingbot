//+------------------------------------------------------------------+
//|                                            LiquiditySweep.mqh    |
//|                         ICT 2022 Trading Bot - Liquidity Sweep    |
//|                 BSL/SSL Detection & Liquidity Sweep Confirmation  |
//+------------------------------------------------------------------+
#ifndef LIQUIDITY_SWEEP_MQH
#define LIQUIDITY_SWEEP_MQH

//--- Liquidity type
enum ENUM_LIQUIDITY_TYPE
{
   LIQ_BUYSIDE,       // Buy-side liquidity (above swing highs / equal highs)
   LIQ_SELLSIDE       // Sell-side liquidity (below swing lows / equal lows)
};

//--- Liquidity pool data
struct LiquidityPool
{
   double            level;         // Price level of the liquidity
   ENUM_LIQUIDITY_TYPE type;       // BSL or SSL
   datetime          time;          // Time of formation
   int               touch_count;   // Number of times price has touched this level
   bool              swept;         // Whether liquidity has been swept
   datetime          sweep_time;    // When it was swept
};

//--- Sweep event
struct SweepEvent
{
   double            level_swept;   // The liquidity level that was swept
   ENUM_LIQUIDITY_TYPE type;       // BSL or SSL
   double            sweep_high;    // Wick high of the sweep candle
   double            sweep_low;     // Wick low of the sweep candle
   double            sweep_close;   // Close of the sweep candle
   datetime          time;          // Time of sweep
   int               bar_index;     // Bar index of sweep
};

//+------------------------------------------------------------------+
//| Liquidity Sweep Analysis Class                                    |
//+------------------------------------------------------------------+
class CLiquiditySweep
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   int               m_swing_lookback;
   double            m_equal_tolerance;    // Points tolerance for "equal" highs/lows
   int               m_max_pools;
   
   LiquidityPool     m_pools[];
   SweepEvent        m_recent_sweeps[];
   int               m_max_sweeps;
   
   void              FindEqualHighs(const double &high[], const datetime &time[], int bars);
   void              FindEqualLows(const double &low[], const datetime &time[], int bars);
   void              FindSwingLiquidity(const double &high[], const double &low[], const datetime &time[], int bars);
   void              DetectSweeps(const double &high[], const double &low[], const double &close[], const datetime &time[], int bars);

public:
                     CLiquiditySweep();
                    ~CLiquiditySweep();
   
   //--- Initialization
   void              Init(string symbol, ENUM_TIMEFRAMES tf, int swing_lookback = 5, 
                         double equal_tolerance_pts = 30, int max_pools = 30);
   
   //--- Detection
   void              Update();
   
   //--- Access
   int               GetPoolCount()    { return ArraySize(m_pools); }
   LiquidityPool     GetPool(int index);
   
   //--- Queries
   bool              HasRecentSweep(ENUM_LIQUIDITY_TYPE type, int within_bars, SweepEvent &sweep);
   bool              GetNearestPool(double price, ENUM_LIQUIDITY_TYPE type, LiquidityPool &pool);
   void              GetActivePools(LiquidityPool &pools[], ENUM_LIQUIDITY_TYPE type);
   bool              IsLiquidityNearby(double price, ENUM_LIQUIDITY_TYPE type, double distance_pts);
   int               GetSweepCount()   { return ArraySize(m_recent_sweeps); }
   SweepEvent        GetSweep(int index);
};

//+------------------------------------------------------------------+
//| Constructor                                                       |
//+------------------------------------------------------------------+
CLiquiditySweep::CLiquiditySweep()
{
   m_symbol = "";
   m_timeframe = PERIOD_M5;
   m_swing_lookback = 5;
   m_equal_tolerance = 30;
   m_max_pools = 30;
   m_max_sweeps = 10;
}

//+------------------------------------------------------------------+
//| Destructor                                                        |
//+------------------------------------------------------------------+
CLiquiditySweep::~CLiquiditySweep() {}

//+------------------------------------------------------------------+
//| Initialize                                                        |
//+------------------------------------------------------------------+
void CLiquiditySweep::Init(string symbol, ENUM_TIMEFRAMES tf, int swing_lookback, 
                           double equal_tolerance_pts, int max_pools)
{
   m_symbol = symbol;
   m_timeframe = tf;
   m_swing_lookback = swing_lookback;
   m_equal_tolerance = equal_tolerance_pts * SymbolInfoDouble(symbol, SYMBOL_POINT);
   m_max_pools = max_pools;
   ArrayResize(m_pools, 0);
   ArrayResize(m_recent_sweeps, 0);
}

//+------------------------------------------------------------------+
//| Update liquidity detection                                        |
//+------------------------------------------------------------------+
void CLiquiditySweep::Update()
{
   int bars_needed = 200;
   double high[], low[], close[];
   datetime time[];
   
   ArraySetAsSeries(high, true);
   ArraySetAsSeries(low, true);
   ArraySetAsSeries(close, true);
   ArraySetAsSeries(time, true);
   
   if(CopyHigh(m_symbol, m_timeframe, 0, bars_needed, high) < bars_needed) return;
   if(CopyLow(m_symbol, m_timeframe, 0, bars_needed, low) < bars_needed) return;
   if(CopyClose(m_symbol, m_timeframe, 0, bars_needed, close) < bars_needed) return;
   if(CopyTime(m_symbol, m_timeframe, 0, bars_needed, time) < bars_needed) return;
   
   //--- Clear and rebuild
   ArrayResize(m_pools, 0);
   ArrayResize(m_recent_sweeps, 0);
   
   //--- Find liquidity pools
   FindSwingLiquidity(high, low, time, bars_needed);
   FindEqualHighs(high, time, bars_needed);
   FindEqualLows(low, time, bars_needed);
   
   //--- Detect sweeps of liquidity
   DetectSweeps(high, low, close, time, bars_needed);
}

//+------------------------------------------------------------------+
//| Find swing high/low based liquidity                              |
//+------------------------------------------------------------------+
void CLiquiditySweep::FindSwingLiquidity(const double &high[], const double &low[], 
                                          const datetime &time[], int bars)
{
   for(int i = bars - m_swing_lookback - 1; i >= m_swing_lookback; i--)
   {
      //--- Swing high = BSL
      bool is_sh = true;
      for(int j = 1; j <= m_swing_lookback; j++)
      {
         if(high[i - j] >= high[i] || high[i + j] >= high[i])
         { is_sh = false; break; }
      }
      if(is_sh)
      {
         int size = ArraySize(m_pools);
         ArrayResize(m_pools, size + 1);
         m_pools[size].level = high[i];
         m_pools[size].type = LIQ_BUYSIDE;
         m_pools[size].time = time[i];
         m_pools[size].touch_count = 1;
         m_pools[size].swept = false;
         m_pools[size].sweep_time = 0;
      }
      
      //--- Swing low = SSL
      bool is_sl = true;
      for(int j = 1; j <= m_swing_lookback; j++)
      {
         if(low[i - j] <= low[i] || low[i + j] <= low[i])
         { is_sl = false; break; }
      }
      if(is_sl)
      {
         int size = ArraySize(m_pools);
         ArrayResize(m_pools, size + 1);
         m_pools[size].level = low[i];
         m_pools[size].type = LIQ_SELLSIDE;
         m_pools[size].time = time[i];
         m_pools[size].touch_count = 1;
         m_pools[size].swept = false;
         m_pools[size].sweep_time = 0;
      }
   }
}

//+------------------------------------------------------------------+
//| Find equal highs (BSL clusters)                                  |
//+------------------------------------------------------------------+
void CLiquiditySweep::FindEqualHighs(const double &high[], const datetime &time[], int bars)
{
   for(int i = bars - 1; i >= 1; i--)
   {
      for(int j = i - 1; j >= 0; j--)
      {
         if(MathAbs(high[i] - high[j]) <= m_equal_tolerance)
         {
            //--- Check if this level already exists
            bool exists = false;
            for(int k = 0; k < ArraySize(m_pools); k++)
            {
               if(m_pools[k].type == LIQ_BUYSIDE && MathAbs(m_pools[k].level - high[i]) <= m_equal_tolerance)
               {
                  m_pools[k].touch_count++;
                  exists = true;
                  break;
               }
            }
            if(!exists)
            {
               int size = ArraySize(m_pools);
               ArrayResize(m_pools, size + 1);
               m_pools[size].level = high[i];
               m_pools[size].type = LIQ_BUYSIDE;
               m_pools[size].time = time[i];
               m_pools[size].touch_count = 2;
               m_pools[size].swept = false;
               m_pools[size].sweep_time = 0;
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Find equal lows (SSL clusters)                                   |
//+------------------------------------------------------------------+
void CLiquiditySweep::FindEqualLows(const double &low[], const datetime &time[], int bars)
{
   for(int i = bars - 1; i >= 1; i--)
   {
      for(int j = i - 1; j >= 0; j--)
      {
         if(MathAbs(low[i] - low[j]) <= m_equal_tolerance)
         {
            bool exists = false;
            for(int k = 0; k < ArraySize(m_pools); k++)
            {
               if(m_pools[k].type == LIQ_SELLSIDE && MathAbs(m_pools[k].level - low[i]) <= m_equal_tolerance)
               {
                  m_pools[k].touch_count++;
                  exists = true;
                  break;
               }
            }
            if(!exists)
            {
               int size = ArraySize(m_pools);
               ArrayResize(m_pools, size + 1);
               m_pools[size].level = low[i];
               m_pools[size].type = LIQ_SELLSIDE;
               m_pools[size].time = time[i];
               m_pools[size].touch_count = 2;
               m_pools[size].swept = false;
               m_pools[size].sweep_time = 0;
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Detect liquidity sweeps                                          |
//+------------------------------------------------------------------+
void CLiquiditySweep::DetectSweeps(const double &high[], const double &low[], 
                                    const double &close[], const datetime &time[], int bars)
{
   for(int p = 0; p < ArraySize(m_pools); p++)
   {
      if(m_pools[p].swept) continue;
      
      //--- Check recent bars for sweep
      for(int i = 10; i >= 0; i--)
      {
         if(m_pools[p].type == LIQ_BUYSIDE)
         {
            //--- BSL sweep: wick above the level but close below it
            if(high[i] > m_pools[p].level && close[i] < m_pools[p].level)
            {
               m_pools[p].swept = true;
               m_pools[p].sweep_time = time[i];
               
               int size = ArraySize(m_recent_sweeps);
               ArrayResize(m_recent_sweeps, size + 1);
               m_recent_sweeps[size].level_swept = m_pools[p].level;
               m_recent_sweeps[size].type = LIQ_BUYSIDE;
               m_recent_sweeps[size].sweep_high = high[i];
               m_recent_sweeps[size].sweep_low = low[i];
               m_recent_sweeps[size].sweep_close = close[i];
               m_recent_sweeps[size].time = time[i];
               m_recent_sweeps[size].bar_index = i;
               break;
            }
         }
         else // LIQ_SELLSIDE
         {
            //--- SSL sweep: wick below the level but close above it
            if(low[i] < m_pools[p].level && close[i] > m_pools[p].level)
            {
               m_pools[p].swept = true;
               m_pools[p].sweep_time = time[i];
               
               int size = ArraySize(m_recent_sweeps);
               ArrayResize(m_recent_sweeps, size + 1);
               m_recent_sweeps[size].level_swept = m_pools[p].level;
               m_recent_sweeps[size].type = LIQ_SELLSIDE;
               m_recent_sweeps[size].sweep_high = high[i];
               m_recent_sweeps[size].sweep_low = low[i];
               m_recent_sweeps[size].sweep_close = close[i];
               m_recent_sweeps[size].time = time[i];
               m_recent_sweeps[size].bar_index = i;
               break;
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Get pool by index                                                 |
//+------------------------------------------------------------------+
LiquidityPool CLiquiditySweep::GetPool(int index)
{
   LiquidityPool empty;
   ZeroMemory(empty);
   if(index < 0 || index >= ArraySize(m_pools))
      return empty;
   return m_pools[index];
}

//+------------------------------------------------------------------+
//| Get sweep by index                                                |
//+------------------------------------------------------------------+
SweepEvent CLiquiditySweep::GetSweep(int index)
{
   SweepEvent empty;
   ZeroMemory(empty);
   if(index < 0 || index >= ArraySize(m_recent_sweeps))
      return empty;
   return m_recent_sweeps[index];
}

//+------------------------------------------------------------------+
//| Check if there was a recent sweep within N bars                  |
//+------------------------------------------------------------------+
bool CLiquiditySweep::HasRecentSweep(ENUM_LIQUIDITY_TYPE type, int within_bars, SweepEvent &sweep)
{
   for(int i = ArraySize(m_recent_sweeps) - 1; i >= 0; i--)
   {
      if(m_recent_sweeps[i].type == type && m_recent_sweeps[i].bar_index <= within_bars)
      {
         sweep = m_recent_sweeps[i];
         return true;
      }
   }
   return false;
}

//+------------------------------------------------------------------+
//| Get nearest liquidity pool to price                              |
//+------------------------------------------------------------------+
bool CLiquiditySweep::GetNearestPool(double price, ENUM_LIQUIDITY_TYPE type, LiquidityPool &pool)
{
   double min_dist = DBL_MAX;
   bool found = false;
   
   for(int i = 0; i < ArraySize(m_pools); i++)
   {
      if(m_pools[i].swept) continue;
      if(m_pools[i].type != type) continue;
      
      double dist = MathAbs(price - m_pools[i].level);
      if(dist < min_dist)
      {
         min_dist = dist;
         pool = m_pools[i];
         found = true;
      }
   }
   return found;
}

//+------------------------------------------------------------------+
//| Get all active (unswept) pools of a type                         |
//+------------------------------------------------------------------+
void CLiquiditySweep::GetActivePools(LiquidityPool &pools[], ENUM_LIQUIDITY_TYPE type)
{
   ArrayResize(pools, 0);
   for(int i = 0; i < ArraySize(m_pools); i++)
   {
      if(!m_pools[i].swept && m_pools[i].type == type)
      {
         int size = ArraySize(pools);
         ArrayResize(pools, size + 1);
         pools[size] = m_pools[i];
      }
   }
}

//+------------------------------------------------------------------+
//| Check if liquidity pool is near price                            |
//+------------------------------------------------------------------+
bool CLiquiditySweep::IsLiquidityNearby(double price, ENUM_LIQUIDITY_TYPE type, double distance_pts)
{
   double distance = distance_pts * SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   
   for(int i = 0; i < ArraySize(m_pools); i++)
   {
      if(m_pools[i].swept) continue;
      if(m_pools[i].type != type) continue;
      
      if(MathAbs(price - m_pools[i].level) <= distance)
         return true;
   }
   return false;
}

#endif // LIQUIDITY_SWEEP_MQH
