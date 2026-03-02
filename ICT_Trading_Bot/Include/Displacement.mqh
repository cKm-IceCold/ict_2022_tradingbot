//+------------------------------------------------------------------+
//|                                             Displacement.mqh     |
//|                         ICT 2022 Trading Bot - Displacement      |
//|                     Displacement Candle Detection via ATR         |
//+------------------------------------------------------------------+
#ifndef DISPLACEMENT_MQH
#define DISPLACEMENT_MQH

//--- Displacement direction
enum ENUM_DISPLACEMENT_DIR
{
   DISP_NONE,
   DISP_BULLISH,      // Strong bullish candle
   DISP_BEARISH       // Strong bearish candle
};

//--- Displacement event data
struct DisplacementCandle
{
   double            open;
   double            high;
   double            low;
   double            close;
   double            body_size;
   double            atr_value;
   ENUM_DISPLACEMENT_DIR direction;
   datetime          time;
   int               bar_index;
};

//+------------------------------------------------------------------+
//| Displacement Candle Detection Class                               |
//+------------------------------------------------------------------+
class CDisplacement
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   double            m_atr_multiplier;    // Body must be > ATR * multiplier
   double            m_body_ratio_min;    // Min body/range ratio (0.6 = 60%)
   int               m_atr_period;
   int               m_atr_handle;
   
   DisplacementCandle m_recent_displacements[];
   int               m_max_store;

public:
                     CDisplacement();
                    ~CDisplacement();
   
   //--- Initialization
   void              Init(string symbol, ENUM_TIMEFRAMES tf, double atr_mult = 1.5, 
                         double body_ratio = 0.6, int atr_period = 14);
   
   //--- Detection
   void              Update();
   bool              IsDisplacementCandle(int bar_index);
   ENUM_DISPLACEMENT_DIR GetDisplacementDirection(int bar_index);
   
   //--- Access
   bool              HasRecentDisplacement(int within_bars, DisplacementCandle &disp);
   int               GetCount()    { return ArraySize(m_recent_displacements); }
   DisplacementCandle GetDisplacement(int index);
};

//+------------------------------------------------------------------+
//| Constructor                                                       |
//+------------------------------------------------------------------+
CDisplacement::CDisplacement()
{
   m_symbol = "";
   m_timeframe = PERIOD_M5;
   m_atr_multiplier = 1.5;
   m_body_ratio_min = 0.6;
   m_atr_period = 14;
   m_atr_handle = INVALID_HANDLE;
   m_max_store = 20;
}

//+------------------------------------------------------------------+
//| Destructor                                                        |
//+------------------------------------------------------------------+
CDisplacement::~CDisplacement()
{
   if(m_atr_handle != INVALID_HANDLE)
      IndicatorRelease(m_atr_handle);
}

//+------------------------------------------------------------------+
//| Initialize                                                        |
//+------------------------------------------------------------------+
void CDisplacement::Init(string symbol, ENUM_TIMEFRAMES tf, double atr_mult, 
                         double body_ratio, int atr_period)
{
   m_symbol = symbol;
   m_timeframe = tf;
   m_atr_multiplier = atr_mult;
   m_body_ratio_min = body_ratio;
   m_atr_period = atr_period;
   
   //--- Create ATR indicator handle
   if(m_atr_handle != INVALID_HANDLE)
      IndicatorRelease(m_atr_handle);
   m_atr_handle = iATR(m_symbol, m_timeframe, m_atr_period);
   
   ArrayResize(m_recent_displacements, 0);
}

//+------------------------------------------------------------------+
//| Update displacement detection                                     |
//+------------------------------------------------------------------+
void CDisplacement::Update()
{
   if(m_atr_handle == INVALID_HANDLE) return;
   
   int bars_needed = 100;
   double open[], high[], low[], close[], atr[];
   datetime time[];
   
   ArraySetAsSeries(open, true);
   ArraySetAsSeries(high, true);
   ArraySetAsSeries(low, true);
   ArraySetAsSeries(close, true);
   ArraySetAsSeries(atr, true);
   ArraySetAsSeries(time, true);
   
   if(CopyOpen(m_symbol, m_timeframe, 0, bars_needed, open) < bars_needed) return;
   if(CopyHigh(m_symbol, m_timeframe, 0, bars_needed, high) < bars_needed) return;
   if(CopyLow(m_symbol, m_timeframe, 0, bars_needed, low) < bars_needed) return;
   if(CopyClose(m_symbol, m_timeframe, 0, bars_needed, close) < bars_needed) return;
   if(CopyBuffer(m_atr_handle, 0, 0, bars_needed, atr) < bars_needed) return;
   if(CopyTime(m_symbol, m_timeframe, 0, bars_needed, time) < bars_needed) return;
   
   //--- Clear and rebuild recent displacements
   ArrayResize(m_recent_displacements, 0);
   
   //--- Scan for displacement candles (skip bar 0 as it's forming)
   for(int i = 1; i < bars_needed - 1; i++)
   {
      double body = MathAbs(close[i] - open[i]);
      double range = high[i] - low[i];
      
      if(range == 0) continue;
      
      double body_ratio = body / range;
      double atr_val = atr[i];
      
      //--- Displacement criteria:
      //    1. Body > ATR * multiplier (strong momentum)
      //    2. Body/Range ratio > minimum (clean candle, small wicks)
      if(body >= atr_val * m_atr_multiplier && body_ratio >= m_body_ratio_min)
      {
         int size = ArraySize(m_recent_displacements);
         if(size >= m_max_store) break;
         
         ArrayResize(m_recent_displacements, size + 1);
         m_recent_displacements[size].open = open[i];
         m_recent_displacements[size].high = high[i];
         m_recent_displacements[size].low = low[i];
         m_recent_displacements[size].close = close[i];
         m_recent_displacements[size].body_size = body;
         m_recent_displacements[size].atr_value = atr_val;
         m_recent_displacements[size].time = time[i];
         m_recent_displacements[size].bar_index = i;
         
         if(close[i] > open[i])
            m_recent_displacements[size].direction = DISP_BULLISH;
         else
            m_recent_displacements[size].direction = DISP_BEARISH;
      }
   }
}

//+------------------------------------------------------------------+
//| Check if a specific bar is a displacement candle                  |
//+------------------------------------------------------------------+
bool CDisplacement::IsDisplacementCandle(int bar_index)
{
   if(m_atr_handle == INVALID_HANDLE) return false;
   
   double open[1], high[1], low[1], close[1], atr[1];
   
   if(CopyOpen(m_symbol, m_timeframe, bar_index, 1, open) < 1) return false;
   if(CopyHigh(m_symbol, m_timeframe, bar_index, 1, high) < 1) return false;
   if(CopyLow(m_symbol, m_timeframe, bar_index, 1, low) < 1) return false;
   if(CopyClose(m_symbol, m_timeframe, bar_index, 1, close) < 1) return false;
   if(CopyBuffer(m_atr_handle, 0, bar_index, 1, atr) < 1) return false;
   
   double body = MathAbs(close[0] - open[0]);
   double range = high[0] - low[0];
   
   if(range == 0) return false;
   
   return (body >= atr[0] * m_atr_multiplier && (body / range) >= m_body_ratio_min);
}

//+------------------------------------------------------------------+
//| Get displacement direction for a specific bar                    |
//+------------------------------------------------------------------+
ENUM_DISPLACEMENT_DIR CDisplacement::GetDisplacementDirection(int bar_index)
{
   if(!IsDisplacementCandle(bar_index)) return DISP_NONE;
   
   double open[1], close[1];
   if(CopyOpen(m_symbol, m_timeframe, bar_index, 1, open) < 1) return DISP_NONE;
   if(CopyClose(m_symbol, m_timeframe, bar_index, 1, close) < 1) return DISP_NONE;
   
   if(close[0] > open[0]) return DISP_BULLISH;
   if(close[0] < open[0]) return DISP_BEARISH;
   return DISP_NONE;
}

//+------------------------------------------------------------------+
//| Check for recent displacement within N bars                      |
//+------------------------------------------------------------------+
bool CDisplacement::HasRecentDisplacement(int within_bars, DisplacementCandle &disp)
{
   for(int i = 0; i < ArraySize(m_recent_displacements); i++)
   {
      if(m_recent_displacements[i].bar_index <= within_bars)
      {
         disp = m_recent_displacements[i];
         return true;
      }
   }
   return false;
}

//+------------------------------------------------------------------+
//| Get displacement by index                                         |
//+------------------------------------------------------------------+
DisplacementCandle CDisplacement::GetDisplacement(int index)
{
   DisplacementCandle empty;
   ZeroMemory(empty);
   if(index < 0 || index >= ArraySize(m_recent_displacements))
      return empty;
   return m_recent_displacements[index];
}

#endif // DISPLACEMENT_MQH
