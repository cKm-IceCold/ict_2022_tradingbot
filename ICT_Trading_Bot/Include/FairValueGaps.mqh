//+------------------------------------------------------------------+
//|                                              FairValueGaps.mqh   |
//|                         ICT 2022 Trading Bot - Fair Value Gaps    |
//|                         FVG / Imbalance Detection & Tracking      |
//+------------------------------------------------------------------+
#ifndef FAIR_VALUE_GAPS_MQH
#define FAIR_VALUE_GAPS_MQH

//--- FVG direction
enum ENUM_FVG_TYPE
{
   FVG_BULLISH,       // Gap up (candle[2].high < candle[0].low)
   FVG_BEARISH        // Gap down (candle[2].low > candle[0].high)
};

//--- FVG fill status
enum ENUM_FVG_STATUS
{
   FVG_UNFILLED,      // Price hasn't returned
   FVG_PARTIAL,       // Partially filled
   FVG_FILLED         // Fully filled / mitigated
};

//--- FVG data structure
struct FVGZone
{
   double            top;           // Upper boundary of FVG
   double            bottom;        // Lower boundary of FVG
   double            midpoint;      // 50% of FVG (CE - consequent encroachment)
   ENUM_FVG_TYPE     type;          // Bullish or bearish
   ENUM_FVG_STATUS   status;        // Fill status
   datetime          time;          // Time of the middle candle
   int               bar_index;     // Bar index of middle candle when detected
   bool              is_key_level;  // Flagged as HTF key level
};

//+------------------------------------------------------------------+
//| Fair Value Gap Analysis Class                                     |
//+------------------------------------------------------------------+
class CFairValueGaps
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   int               m_max_fvgs;
   FVGZone           m_fvgs[];
   double            m_min_fvg_size;    // Minimum FVG size in points
   
   void              CheckFillStatus(const double &high[], const double &low[]);

public:
                     CFairValueGaps();
                    ~CFairValueGaps();
   
   //--- Initialization
   void              Init(string symbol, ENUM_TIMEFRAMES tf, int max_fvgs = 30, double min_size_pts = 0);
   
   //--- Detection
   void              Update();
   
   //--- Access
   int               GetCount()        { return ArraySize(m_fvgs); }
   int               GetUnfilledCount();
   FVGZone           GetFVG(int index);
   
   //--- Queries
   bool              IsPriceInFVG(double price, FVGZone &zone);
   bool              GetNearestUnfilledFVG(double price, ENUM_FVG_TYPE type, FVGZone &zone);
   void              GetUnfilledFVGs(FVGZone &zones[], ENUM_FVG_TYPE type);
   
   //--- Key levels
   void              MarkAsKeyLevel(int index);
   bool              IsPriceAtKeyLevel(double price, FVGZone &zone, double tolerance_pts = 50);
};

//+------------------------------------------------------------------+
//| Constructor                                                       |
//+------------------------------------------------------------------+
CFairValueGaps::CFairValueGaps()
{
   m_symbol = "";
   m_timeframe = PERIOD_H1;
   m_max_fvgs = 30;
   m_min_fvg_size = 0;
}

//+------------------------------------------------------------------+
//| Destructor                                                        |
//+------------------------------------------------------------------+
CFairValueGaps::~CFairValueGaps() {}

//+------------------------------------------------------------------+
//| Initialize                                                        |
//+------------------------------------------------------------------+
void CFairValueGaps::Init(string symbol, ENUM_TIMEFRAMES tf, int max_fvgs, double min_size_pts)
{
   m_symbol = symbol;
   m_timeframe = tf;
   m_max_fvgs = max_fvgs;
   m_min_fvg_size = min_size_pts * SymbolInfoDouble(symbol, SYMBOL_POINT);
   ArrayResize(m_fvgs, 0);
}

//+------------------------------------------------------------------+
//| Update FVG detection                                              |
//+------------------------------------------------------------------+
void CFairValueGaps::Update()
{
   int bars_needed = 200;
   double high[], low[];
   datetime time[];
   
   ArraySetAsSeries(high, true);
   ArraySetAsSeries(low, true);
   ArraySetAsSeries(time, true);
   
   if(CopyHigh(m_symbol, m_timeframe, 0, bars_needed, high) < bars_needed) return;
   if(CopyLow(m_symbol, m_timeframe, 0, bars_needed, low) < bars_needed) return;
   if(CopyTime(m_symbol, m_timeframe, 0, bars_needed, time) < bars_needed) return;
   
   //--- Clear and rebuild (keeps it fresh each update)
   ArrayResize(m_fvgs, 0);
   
   //--- Scan for FVGs (3-candle pattern, skip bar 0 as it's forming)
   for(int i = bars_needed - 3; i >= 1; i--)
   {
      //--- Bullish FVG: candle[i+2].high < candle[i].low (gap between them)
      //    In series arrays: i is current, i+1 is previous, i+2 is two bars back
      //    But since we go from old to new: candle at i+2 is older
      //    Bullish FVG: older candle high < newer candle low
      if(high[i + 2] < low[i])
      {
         double gap_size = low[i] - high[i + 2];
         if(gap_size >= m_min_fvg_size)
         {
            int size = ArraySize(m_fvgs);
            ArrayResize(m_fvgs, size + 1);
            m_fvgs[size].bottom = high[i + 2];
            m_fvgs[size].top = low[i];
            m_fvgs[size].midpoint = (m_fvgs[size].top + m_fvgs[size].bottom) / 2.0;
            m_fvgs[size].type = FVG_BULLISH;
            m_fvgs[size].status = FVG_UNFILLED;
            m_fvgs[size].time = time[i + 1];  // Middle candle time
            m_fvgs[size].bar_index = i + 1;
            m_fvgs[size].is_key_level = false;
         }
      }
      
      //--- Bearish FVG: candle[i+2].low > candle[i].high
      if(low[i + 2] > high[i])
      {
         double gap_size = low[i + 2] - high[i];
         if(gap_size >= m_min_fvg_size)
         {
            int size = ArraySize(m_fvgs);
            ArrayResize(m_fvgs, size + 1);
            m_fvgs[size].top = low[i + 2];
            m_fvgs[size].bottom = high[i];
            m_fvgs[size].midpoint = (m_fvgs[size].top + m_fvgs[size].bottom) / 2.0;
            m_fvgs[size].type = FVG_BEARISH;
            m_fvgs[size].status = FVG_UNFILLED;
            m_fvgs[size].time = time[i + 1];
            m_fvgs[size].bar_index = i + 1;
            m_fvgs[size].is_key_level = false;
         }
      }
   }
   
   //--- Update fill status with recent price action
   CheckFillStatus(high, low);
   
   //--- Trim to max
   if(ArraySize(m_fvgs) > m_max_fvgs)
   {
      int excess = ArraySize(m_fvgs) - m_max_fvgs;
      for(int i = 0; i < ArraySize(m_fvgs) - excess; i++)
         m_fvgs[i] = m_fvgs[i + excess];
      ArrayResize(m_fvgs, m_max_fvgs);
   }
}

//+------------------------------------------------------------------+
//| Check FVG fill status with price action                          |
//+------------------------------------------------------------------+
void CFairValueGaps::CheckFillStatus(const double &high[], const double &low[])
{
   for(int f = 0; f < ArraySize(m_fvgs); f++)
   {
      if(m_fvgs[f].status == FVG_FILLED) continue;
      
      //--- Check bars after FVG formation
      for(int i = m_fvgs[f].bar_index - 1; i >= 0; i--)
      {
         if(m_fvgs[f].type == FVG_BULLISH)
         {
            //--- Price dipped into the FVG
            if(low[i] <= m_fvgs[f].top)
            {
               if(low[i] <= m_fvgs[f].bottom)
                  m_fvgs[f].status = FVG_FILLED;
               else
                  m_fvgs[f].status = FVG_PARTIAL;
            }
         }
         else // FVG_BEARISH
         {
            if(high[i] >= m_fvgs[f].bottom)
            {
               if(high[i] >= m_fvgs[f].top)
                  m_fvgs[f].status = FVG_FILLED;
               else
                  m_fvgs[f].status = FVG_PARTIAL;
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Get count of unfilled FVGs                                       |
//+------------------------------------------------------------------+
int CFairValueGaps::GetUnfilledCount()
{
   int count = 0;
   for(int i = 0; i < ArraySize(m_fvgs); i++)
      if(m_fvgs[i].status != FVG_FILLED) count++;
   return count;
}

//+------------------------------------------------------------------+
//| Get FVG by index                                                  |
//+------------------------------------------------------------------+
FVGZone CFairValueGaps::GetFVG(int index)
{
   FVGZone empty;
   ZeroMemory(empty);
   if(index < 0 || index >= ArraySize(m_fvgs))
      return empty;
   return m_fvgs[index];
}

//+------------------------------------------------------------------+
//| Check if current price is inside any FVG                          |
//+------------------------------------------------------------------+
bool CFairValueGaps::IsPriceInFVG(double price, FVGZone &zone)
{
   for(int i = ArraySize(m_fvgs) - 1; i >= 0; i--)
   {
      if(m_fvgs[i].status == FVG_FILLED) continue;
      if(price >= m_fvgs[i].bottom && price <= m_fvgs[i].top)
      {
         zone = m_fvgs[i];
         return true;
      }
   }
   return false;
}

//+------------------------------------------------------------------+
//| Get nearest unfilled FVG of specified type                        |
//+------------------------------------------------------------------+
bool CFairValueGaps::GetNearestUnfilledFVG(double price, ENUM_FVG_TYPE type, FVGZone &zone)
{
   double min_dist = DBL_MAX;
   bool found = false;
   
   for(int i = 0; i < ArraySize(m_fvgs); i++)
   {
      if(m_fvgs[i].status == FVG_FILLED) continue;
      if(m_fvgs[i].type != type) continue;
      
      double dist = MathAbs(price - m_fvgs[i].midpoint);
      if(dist < min_dist)
      {
         min_dist = dist;
         zone = m_fvgs[i];
         found = true;
      }
   }
   return found;
}

//+------------------------------------------------------------------+
//| Get all unfilled FVGs of a specific type                          |
//+------------------------------------------------------------------+
void CFairValueGaps::GetUnfilledFVGs(FVGZone &zones[], ENUM_FVG_TYPE type)
{
   ArrayResize(zones, 0);
   for(int i = 0; i < ArraySize(m_fvgs); i++)
   {
      if(m_fvgs[i].status != FVG_FILLED && m_fvgs[i].type == type)
      {
         int size = ArraySize(zones);
         ArrayResize(zones, size + 1);
         zones[size] = m_fvgs[i];
      }
   }
}

//+------------------------------------------------------------------+
//| Mark FVG as key level                                             |
//+------------------------------------------------------------------+
void CFairValueGaps::MarkAsKeyLevel(int index)
{
   if(index >= 0 && index < ArraySize(m_fvgs))
      m_fvgs[index].is_key_level = true;
}

//+------------------------------------------------------------------+
//| Check if price is at a key level FVG                              |
//+------------------------------------------------------------------+
bool CFairValueGaps::IsPriceAtKeyLevel(double price, FVGZone &zone, double tolerance_pts)
{
   double tolerance = tolerance_pts * SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   
   for(int i = ArraySize(m_fvgs) - 1; i >= 0; i--)
   {
      if(!m_fvgs[i].is_key_level) continue;
      if(m_fvgs[i].status == FVG_FILLED) continue;
      
      if(price >= (m_fvgs[i].bottom - tolerance) && price <= (m_fvgs[i].top + tolerance))
      {
         zone = m_fvgs[i];
         return true;
      }
   }
   return false;
}

#endif // FAIR_VALUE_GAPS_MQH
