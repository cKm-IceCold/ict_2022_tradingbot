//+------------------------------------------------------------------+
//|                                             RiskManager.mqh      |
//|                         ICT 2022 Trading Bot - Risk Management   |
//|                    1% Risk Per Trade, Lot Size Calculator         |
//+------------------------------------------------------------------+
#ifndef RISK_MANAGER_MQH
#define RISK_MANAGER_MQH

//+------------------------------------------------------------------+
//| Risk Manager Class                                                |
//+------------------------------------------------------------------+
class CRiskManager
{
private:
   string            m_symbol;
   double            m_risk_percent;      // Risk per trade (e.g., 1.0 = 1%)
   double            m_max_lot;           // Max lot size cap
   double            m_min_lot;           // Min lot from broker

public:
                     CRiskManager();
                    ~CRiskManager();
   
   //--- Initialization
   void              Init(string symbol, double risk_percent = 1.0, double max_lot = 10.0);
   
   //--- Lot calculation
   double            CalculateLotSize(double entry_price, double sl_price);
   double            GetRiskAmount();
   
   //--- Utility
   double            GetPipValue();
   double            GetPointValue();
   int               GetDigits();
   double            NormalizeLot(double lot);
   
   //--- Trade parameters
   double            GetMinLot()          { return m_min_lot; }
   double            GetMaxLot()          { return m_max_lot; }
   double            GetRiskPercent()     { return m_risk_percent; }
   double            GetAccountBalance();
   double            GetSpread();
   double            GetMaxSpreadPts();
};

//+------------------------------------------------------------------+
//| Constructor                                                       |
//+------------------------------------------------------------------+
CRiskManager::CRiskManager()
{
   m_symbol = "";
   m_risk_percent = 1.0;
   m_max_lot = 10.0;
   m_min_lot = 0.01;
}

//+------------------------------------------------------------------+
//| Destructor                                                        |
//+------------------------------------------------------------------+
CRiskManager::~CRiskManager() {}

//+------------------------------------------------------------------+
//| Initialize                                                        |
//+------------------------------------------------------------------+
void CRiskManager::Init(string symbol, double risk_percent, double max_lot)
{
   m_symbol = symbol;
   m_risk_percent = risk_percent;
   m_max_lot = max_lot;
   m_min_lot = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
}

//+------------------------------------------------------------------+
//| Calculate lot size based on 1% risk                              |
//+------------------------------------------------------------------+
double CRiskManager::CalculateLotSize(double entry_price, double sl_price)
{
   //--- Get account balance and risk amount
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double risk_amount = balance * (m_risk_percent / 100.0);
   
   //--- Calculate SL distance in points
   double sl_distance = MathAbs(entry_price - sl_price);
   if(sl_distance == 0) return m_min_lot;
   
   //--- Get tick value and tick size
   double tick_value = SymbolInfoDouble(m_symbol, SYMBOL_TRADE_TICK_VALUE);
   double tick_size = SymbolInfoDouble(m_symbol, SYMBOL_TRADE_TICK_SIZE);
   
   if(tick_value == 0 || tick_size == 0) return m_min_lot;
   
   //--- Calculate lot size
   //    lot_size = risk_amount / (sl_distance / tick_size * tick_value)
   double sl_ticks = sl_distance / tick_size;
   double lot_size = risk_amount / (sl_ticks * tick_value);
   
   //--- Normalize and clamp
   return NormalizeLot(lot_size);
}

//+------------------------------------------------------------------+
//| Get risk amount in account currency                              |
//+------------------------------------------------------------------+
double CRiskManager::GetRiskAmount()
{
   return AccountInfoDouble(ACCOUNT_BALANCE) * (m_risk_percent / 100.0);
}

//+------------------------------------------------------------------+
//| Get pip value for the symbol                                      |
//+------------------------------------------------------------------+
double CRiskManager::GetPipValue()
{
   int digits = (int)SymbolInfoInteger(m_symbol, SYMBOL_DIGITS);
   double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   
   //--- For 5-digit forex pairs, 1 pip = 10 points
   //--- For 3-digit pairs (JPY), 1 pip = 10 points
   //--- For 2-digit (gold), 1 pip = 10 points
   if(digits == 5 || digits == 3)
      return point * 10;
   else
      return point;
}

//+------------------------------------------------------------------+
//| Get point value                                                   |
//+------------------------------------------------------------------+
double CRiskManager::GetPointValue()
{
   return SymbolInfoDouble(m_symbol, SYMBOL_POINT);
}

//+------------------------------------------------------------------+
//| Get symbol digits                                                 |
//+------------------------------------------------------------------+
int CRiskManager::GetDigits()
{
   return (int)SymbolInfoInteger(m_symbol, SYMBOL_DIGITS);
}

//+------------------------------------------------------------------+
//| Normalize lot size to broker constraints                         |
//+------------------------------------------------------------------+
double CRiskManager::NormalizeLot(double lot)
{
   double min_lot = SymbolInfoDouble(m_symbol, SYMBOL_VOLUME_MIN);
   double max_lot = SymbolInfoDouble(m_symbol, SYMBOL_VOLUME_MAX);
   double lot_step = SymbolInfoDouble(m_symbol, SYMBOL_VOLUME_STEP);
   
   //--- Clamp between min/max
   if(lot < min_lot) lot = min_lot;
   if(lot > max_lot) lot = max_lot;
   if(lot > m_max_lot) lot = m_max_lot;
   
   //--- Normalize to lot step
   if(lot_step > 0)
      lot = MathFloor(lot / lot_step) * lot_step;
   
   //--- Round to 2 decimal places
   lot = NormalizeDouble(lot, 2);
   
   return lot;
}

//+------------------------------------------------------------------+
//| Get account balance                                               |
//+------------------------------------------------------------------+
double CRiskManager::GetAccountBalance()
{
   return AccountInfoDouble(ACCOUNT_BALANCE);
}

//+------------------------------------------------------------------+
//| Get current spread in points                                      |
//+------------------------------------------------------------------+
double CRiskManager::GetSpread()
{
   return (double)SymbolInfoInteger(m_symbol, SYMBOL_SPREAD);
}

//+------------------------------------------------------------------+
//| Get max spread in points                                          |
//+------------------------------------------------------------------+
double CRiskManager::GetMaxSpreadPts()
{
   return m_max_lot; // Placeholder - max spread is set externally
}

#endif // RISK_MANAGER_MQH
