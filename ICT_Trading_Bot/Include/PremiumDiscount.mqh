//+------------------------------------------------------------------+
//|                                          PremiumDiscount.mqh     |
//|                         ICT 2022 Trading Bot - Premium/Discount  |
//|                    Determine if price is in premium or discount   |
//+------------------------------------------------------------------+
#ifndef PREMIUM_DISCOUNT_MQH
#define PREMIUM_DISCOUNT_MQH

//--- Zone type
enum ENUM_PD_ZONE
{
   PD_PREMIUM,        // Above equilibrium (sell zone)
   PD_DISCOUNT,       // Below equilibrium (buy zone)
   PD_EQUILIBRIUM     // At the 50% level
};

//--- Premium/Discount data
struct PDZoneInfo
{
   double            swing_high;
   double            swing_low;
   double            equilibrium;     // 50% of range
   double            premium_start;   // 50% level (same as equilibrium)
   double            deep_premium;    // 75% of range
   double            deep_discount;   // 25% of range
   ENUM_PD_ZONE      current_zone;
};

//+------------------------------------------------------------------+
//| Premium/Discount Zone Class                                       |
//+------------------------------------------------------------------+
class CPremiumDiscount
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   int               m_lookback_bars;    // Bars to find swing range
   
   PDZoneInfo        m_zone_info;
   
   void              FindSwingRange(double &swing_high, double &swing_low);

public:
                     CPremiumDiscount();
                    ~CPremiumDiscount();
   
   //--- Initialization
   void              Init(string symbol, ENUM_TIMEFRAMES tf, int lookback = 100);
   
   //--- Analysis
   void              Update();
   
   //--- Queries
   ENUM_PD_ZONE      GetCurrentZone()       { return m_zone_info.current_zone; }
   PDZoneInfo        GetZoneInfo()           { return m_zone_info; }
   double            GetEquilibrium()        { return m_zone_info.equilibrium; }
   bool              IsInPremium(double price);
   bool              IsInDiscount(double price);
   bool              IsInDeepPremium(double price);
   bool              IsInDeepDiscount(double price);
   
   //--- Filter: Buy only in discount, sell only in premium
   bool              AllowBuy(double price)  { return IsInDiscount(price); }
   bool              AllowSell(double price) { return IsInPremium(price); }
   
   //--- Utility
   string            ZoneToString(ENUM_PD_ZONE zone);
   string            GetCurrentZoneString();
};

//+------------------------------------------------------------------+
//| Constructor                                                       |
//+------------------------------------------------------------------+
CPremiumDiscount::CPremiumDiscount()
{
   m_symbol = "";
   m_timeframe = PERIOD_H1;
   m_lookback_bars = 100;
}

//+------------------------------------------------------------------+
//| Destructor                                                        |
//+------------------------------------------------------------------+
CPremiumDiscount::~CPremiumDiscount() {}

//+------------------------------------------------------------------+
//| Initialize                                                        |
//+------------------------------------------------------------------+
void CPremiumDiscount::Init(string symbol, ENUM_TIMEFRAMES tf, int lookback)
{
   m_symbol = symbol;
   m_timeframe = tf;
   m_lookback_bars = lookback;
   ZeroMemory(m_zone_info);
}

//+------------------------------------------------------------------+
//| Find swing high and swing low over lookback period               |
//+------------------------------------------------------------------+
void CPremiumDiscount::FindSwingRange(double &swing_high, double &swing_low)
{
   double high[], low[];
   ArraySetAsSeries(high, true);
   ArraySetAsSeries(low, true);
   
   if(CopyHigh(m_symbol, m_timeframe, 0, m_lookback_bars, high) < m_lookback_bars) return;
   if(CopyLow(m_symbol, m_timeframe, 0, m_lookback_bars, low) < m_lookback_bars) return;
   
   swing_high = high[0];
   swing_low = low[0];
   
   for(int i = 1; i < m_lookback_bars; i++)
   {
      if(high[i] > swing_high) swing_high = high[i];
      if(low[i] < swing_low)   swing_low = low[i];
   }
}

//+------------------------------------------------------------------+
//| Update premium/discount analysis                                  |
//+------------------------------------------------------------------+
void CPremiumDiscount::Update()
{
   double swing_high = 0, swing_low = 0;
   FindSwingRange(swing_high, swing_low);
   
   if(swing_high == 0 || swing_low == 0 || swing_high <= swing_low) return;
   
   double range = swing_high - swing_low;
   
   m_zone_info.swing_high = swing_high;
   m_zone_info.swing_low = swing_low;
   m_zone_info.equilibrium = swing_low + range * 0.5;
   m_zone_info.premium_start = m_zone_info.equilibrium;
   m_zone_info.deep_premium = swing_low + range * 0.75;
   m_zone_info.deep_discount = swing_low + range * 0.25;
   
   //--- Determine current price zone
   double current_price = SymbolInfoDouble(m_symbol, SYMBOL_BID);
   
   if(current_price > m_zone_info.equilibrium)
      m_zone_info.current_zone = PD_PREMIUM;
   else if(current_price < m_zone_info.equilibrium)
      m_zone_info.current_zone = PD_DISCOUNT;
   else
      m_zone_info.current_zone = PD_EQUILIBRIUM;
}

//+------------------------------------------------------------------+
//| Check if price is in premium zone                                 |
//+------------------------------------------------------------------+
bool CPremiumDiscount::IsInPremium(double price)
{
   return price > m_zone_info.equilibrium;
}

//+------------------------------------------------------------------+
//| Check if price is in discount zone                                |
//+------------------------------------------------------------------+
bool CPremiumDiscount::IsInDiscount(double price)
{
   return price < m_zone_info.equilibrium;
}

//+------------------------------------------------------------------+
//| Check if price is in deep premium (>75%)                         |
//+------------------------------------------------------------------+
bool CPremiumDiscount::IsInDeepPremium(double price)
{
   return price > m_zone_info.deep_premium;
}

//+------------------------------------------------------------------+
//| Check if price is in deep discount (<25%)                        |
//+------------------------------------------------------------------+
bool CPremiumDiscount::IsInDeepDiscount(double price)
{
   return price < m_zone_info.deep_discount;
}

//+------------------------------------------------------------------+
//| Zone to string                                                    |
//+------------------------------------------------------------------+
string CPremiumDiscount::ZoneToString(ENUM_PD_ZONE zone)
{
   switch(zone)
   {
      case PD_PREMIUM:     return "PREMIUM (Sell Zone)";
      case PD_DISCOUNT:    return "DISCOUNT (Buy Zone)";
      case PD_EQUILIBRIUM: return "EQUILIBRIUM";
      default:             return "UNKNOWN";
   }
}

//+------------------------------------------------------------------+
//| Get current zone as string                                        |
//+------------------------------------------------------------------+
string CPremiumDiscount::GetCurrentZoneString()
{
   return ZoneToString(m_zone_info.current_zone);
}

#endif // PREMIUM_DISCOUNT_MQH
