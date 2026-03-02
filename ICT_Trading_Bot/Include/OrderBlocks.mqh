//+------------------------------------------------------------------+
//|                                              OrderBlocks.mqh     |
//|                         ICT 2022 Trading Bot - Order Blocks      |
//|                    Bullish/Bearish OB & Breaker Block Detection   |
//+------------------------------------------------------------------+
#ifndef ORDER_BLOCKS_MQH
#define ORDER_BLOCKS_MQH

#include "Displacement.mqh"

//--- Order Block type
enum ENUM_OB_TYPE
{
   OB_BULLISH,        // Last bearish candle before bullish displacement
   OB_BEARISH         // Last bullish candle before bearish displacement
};

//--- Order Block status
enum ENUM_OB_STATUS
{
   OB_ACTIVE,         // Unmitigated, waiting for price return
   OB_MITIGATED,      // Price has returned and filled the OB
   OB_BREAKER         // OB was violated, now acts as opposite zone
};

//--- Order Block data structure
struct OrderBlock
{
   double            high;          // OB candle high
   double            low;           // OB candle low
   double            open;          // OB candle open
   double            close;         // OB candle close
   double            midpoint;      // 50% of the OB
   ENUM_OB_TYPE      type;          // Bullish or bearish
   ENUM_OB_STATUS    status;        // Active, mitigated, or breaker
   datetime          time;          // OB candle time
   int               bar_index;     // Bar index when detected
};

//+------------------------------------------------------------------+
//| Order Block Analysis Class                                        |
//+------------------------------------------------------------------+
class COrderBlocks
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   int               m_max_obs;
   OrderBlock        m_order_blocks[];
   CDisplacement     m_displacement;
   double            m_atr_multiplier; // For displacement detection
   
   void              UpdateMitigationStatus(const double &high[], const double &low[]);
   void              ConvertToBreakers();

public:
                     COrderBlocks();
                    ~COrderBlocks();
   
   //--- Initialization
   void              Init(string symbol, ENUM_TIMEFRAMES tf, int max_obs = 20, double atr_mult = 1.5);
   
   //--- Detection
   void              Update();
   
   //--- Access
   int               GetCount()        { return ArraySize(m_order_blocks); }
   OrderBlock        GetOB(int index);
   
   //--- Queries
   bool              GetNearestActiveOB(double price, ENUM_OB_TYPE type, OrderBlock &ob);
   bool              IsPriceInOB(double price, ENUM_OB_TYPE type, OrderBlock &ob);
   bool              IsPriceInBreakerBlock(double price, OrderBlock &ob);
   void              GetActiveOBs(OrderBlock &obs[], ENUM_OB_TYPE type);
   void              GetBreakerBlocks(OrderBlock &breakers[]);
};

//+------------------------------------------------------------------+
//| Constructor                                                       |
//+------------------------------------------------------------------+
COrderBlocks::COrderBlocks()
{
   m_symbol = "";
   m_timeframe = PERIOD_H1;
   m_max_obs = 20;
   m_atr_multiplier = 1.5;
}

//+------------------------------------------------------------------+
//| Destructor                                                        |
//+------------------------------------------------------------------+
COrderBlocks::~COrderBlocks() {}

//+------------------------------------------------------------------+
//| Initialize                                                        |
//+------------------------------------------------------------------+
void COrderBlocks::Init(string symbol, ENUM_TIMEFRAMES tf, int max_obs, double atr_mult)
{
   m_symbol = symbol;
   m_timeframe = tf;
   m_max_obs = max_obs;
   m_atr_multiplier = atr_mult;
   m_displacement.Init(symbol, tf, atr_mult);
   ArrayResize(m_order_blocks, 0);
}

//+------------------------------------------------------------------+
//| Update Order Block detection                                      |
//+------------------------------------------------------------------+
void COrderBlocks::Update()
{
   int bars_needed = 200;
   double open[], high[], low[], close[];
   datetime time[];
   
   ArraySetAsSeries(open, true);
   ArraySetAsSeries(high, true);
   ArraySetAsSeries(low, true);
   ArraySetAsSeries(close, true);
   ArraySetAsSeries(time, true);
   
   if(CopyOpen(m_symbol, m_timeframe, 0, bars_needed, open) < bars_needed) return;
   if(CopyHigh(m_symbol, m_timeframe, 0, bars_needed, high) < bars_needed) return;
   if(CopyLow(m_symbol, m_timeframe, 0, bars_needed, low) < bars_needed) return;
   if(CopyClose(m_symbol, m_timeframe, 0, bars_needed, close) < bars_needed) return;
   if(CopyTime(m_symbol, m_timeframe, 0, bars_needed, time) < bars_needed) return;
   
   //--- Update displacement detector
   m_displacement.Update();
   
   //--- Clear and rebuild
   ArrayResize(m_order_blocks, 0);
   
   //--- Scan for order blocks
   for(int i = bars_needed - 2; i >= 2; i--)
   {
      //--- Check if candle at i-1 (next candle) is a displacement candle
      bool is_bullish_disp = false;
      bool is_bearish_disp = false;
      
      //--- Bullish displacement: strong bullish candle (close > open, large body)
      double body_i1 = MathAbs(close[i-1] - open[i-1]);
      double range_i1 = high[i-1] - low[i-1];
      if(range_i1 == 0) continue;
      
      double body_ratio = body_i1 / range_i1;
      
      //--- Check if it qualifies as displacement using ATR
      if(m_displacement.IsDisplacementCandle(i-1))
      {
         if(close[i-1] > open[i-1])
            is_bullish_disp = true;
         else
            is_bearish_disp = true;
      }
      
      //--- Bullish OB: bearish candle (close < open) followed by bullish displacement
      if(is_bullish_disp && close[i] < open[i])
      {
         int size = ArraySize(m_order_blocks);
         ArrayResize(m_order_blocks, size + 1);
         m_order_blocks[size].high = high[i];
         m_order_blocks[size].low = low[i];
         m_order_blocks[size].open = open[i];
         m_order_blocks[size].close = close[i];
         m_order_blocks[size].midpoint = (high[i] + low[i]) / 2.0;
         m_order_blocks[size].type = OB_BULLISH;
         m_order_blocks[size].status = OB_ACTIVE;
         m_order_blocks[size].time = time[i];
         m_order_blocks[size].bar_index = i;
      }
      
      //--- Bearish OB: bullish candle (close > open) followed by bearish displacement
      if(is_bearish_disp && close[i] > open[i])
      {
         int size = ArraySize(m_order_blocks);
         ArrayResize(m_order_blocks, size + 1);
         m_order_blocks[size].high = high[i];
         m_order_blocks[size].low = low[i];
         m_order_blocks[size].open = open[i];
         m_order_blocks[size].close = close[i];
         m_order_blocks[size].midpoint = (high[i] + low[i]) / 2.0;
         m_order_blocks[size].type = OB_BEARISH;
         m_order_blocks[size].status = OB_ACTIVE;
         m_order_blocks[size].time = time[i];
         m_order_blocks[size].bar_index = i;
      }
   }
   
   //--- Update mitigation status
   UpdateMitigationStatus(high, low);
   
   //--- Convert mitigated OBs to breaker blocks
   ConvertToBreakers();
   
   //--- Trim to max
   if(ArraySize(m_order_blocks) > m_max_obs)
   {
      int excess = ArraySize(m_order_blocks) - m_max_obs;
      for(int i = 0; i < ArraySize(m_order_blocks) - excess; i++)
         m_order_blocks[i] = m_order_blocks[i + excess];
      ArrayResize(m_order_blocks, m_max_obs);
   }
}

//+------------------------------------------------------------------+
//| Update mitigation / sweep status of OBs                          |
//+------------------------------------------------------------------+
void COrderBlocks::UpdateMitigationStatus(const double &high[], const double &low[])
{
   for(int ob = 0; ob < ArraySize(m_order_blocks); ob++)
   {
      if(m_order_blocks[ob].status != OB_ACTIVE) continue;
      
      //--- Check bars after OB formation
      for(int i = m_order_blocks[ob].bar_index - 1; i >= 0; i--)
      {
         if(m_order_blocks[ob].type == OB_BULLISH)
         {
            //--- Bullish OB mitigated when price closes below OB low
            if(low[i] < m_order_blocks[ob].low)
            {
               m_order_blocks[ob].status = OB_MITIGATED;
               break;
            }
         }
         else // OB_BEARISH
         {
            //--- Bearish OB mitigated when price closes above OB high
            if(high[i] > m_order_blocks[ob].high)
            {
               m_order_blocks[ob].status = OB_MITIGATED;
               break;
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Convert mitigated OBs to breaker blocks                          |
//+------------------------------------------------------------------+
void COrderBlocks::ConvertToBreakers()
{
   for(int i = 0; i < ArraySize(m_order_blocks); i++)
   {
      if(m_order_blocks[i].status == OB_MITIGATED)
      {
         //--- A mitigated bullish OB becomes a bearish breaker
         //--- A mitigated bearish OB becomes a bullish breaker
         m_order_blocks[i].status = OB_BREAKER;
         // Flip the type for breaker usage
         if(m_order_blocks[i].type == OB_BULLISH)
            m_order_blocks[i].type = OB_BEARISH;
         else
            m_order_blocks[i].type = OB_BULLISH;
      }
   }
}

//+------------------------------------------------------------------+
//| Get OB by index                                                   |
//+------------------------------------------------------------------+
OrderBlock COrderBlocks::GetOB(int index)
{
   OrderBlock empty;
   ZeroMemory(empty);
   if(index < 0 || index >= ArraySize(m_order_blocks))
      return empty;
   return m_order_blocks[index];
}

//+------------------------------------------------------------------+
//| Get nearest active OB to current price                            |
//+------------------------------------------------------------------+
bool COrderBlocks::GetNearestActiveOB(double price, ENUM_OB_TYPE type, OrderBlock &ob)
{
   double min_dist = DBL_MAX;
   bool found = false;
   
   for(int i = 0; i < ArraySize(m_order_blocks); i++)
   {
      if(m_order_blocks[i].status != OB_ACTIVE) continue;
      if(m_order_blocks[i].type != type) continue;
      
      double dist = MathAbs(price - m_order_blocks[i].midpoint);
      if(dist < min_dist)
      {
         min_dist = dist;
         ob = m_order_blocks[i];
         found = true;
      }
   }
   return found;
}

//+------------------------------------------------------------------+
//| Check if price is inside an active OB                            |
//+------------------------------------------------------------------+
bool COrderBlocks::IsPriceInOB(double price, ENUM_OB_TYPE type, OrderBlock &ob)
{
   for(int i = ArraySize(m_order_blocks) - 1; i >= 0; i--)
   {
      if(m_order_blocks[i].status != OB_ACTIVE) continue;
      if(m_order_blocks[i].type != type) continue;
      
      if(price >= m_order_blocks[i].low && price <= m_order_blocks[i].high)
      {
         ob = m_order_blocks[i];
         return true;
      }
   }
   return false;
}

//+------------------------------------------------------------------+
//| Check if price is inside a breaker block                         |
//+------------------------------------------------------------------+
bool COrderBlocks::IsPriceInBreakerBlock(double price, OrderBlock &ob)
{
   for(int i = ArraySize(m_order_blocks) - 1; i >= 0; i--)
   {
      if(m_order_blocks[i].status != OB_BREAKER) continue;
      
      if(price >= m_order_blocks[i].low && price <= m_order_blocks[i].high)
      {
         ob = m_order_blocks[i];
         return true;
      }
   }
   return false;
}

//+------------------------------------------------------------------+
//| Get all active OBs of a type                                     |
//+------------------------------------------------------------------+
void COrderBlocks::GetActiveOBs(OrderBlock &obs[], ENUM_OB_TYPE type)
{
   ArrayResize(obs, 0);
   for(int i = 0; i < ArraySize(m_order_blocks); i++)
   {
      if(m_order_blocks[i].status == OB_ACTIVE && m_order_blocks[i].type == type)
      {
         int size = ArraySize(obs);
         ArrayResize(obs, size + 1);
         obs[size] = m_order_blocks[i];
      }
   }
}

//+------------------------------------------------------------------+
//| Get all breaker blocks                                            |
//+------------------------------------------------------------------+
void COrderBlocks::GetBreakerBlocks(OrderBlock &breakers[])
{
   ArrayResize(breakers, 0);
   for(int i = 0; i < ArraySize(m_order_blocks); i++)
   {
      if(m_order_blocks[i].status == OB_BREAKER)
      {
         int size = ArraySize(breakers);
         ArrayResize(breakers, size + 1);
         breakers[size] = m_order_blocks[i];
      }
   }
}

#endif // ORDER_BLOCKS_MQH
