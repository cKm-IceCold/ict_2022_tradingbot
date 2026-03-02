//+------------------------------------------------------------------+
//|                                           TelegramAlert.mqh      |
//|                         ICT 2022 Trading Bot - Telegram Alerts   |
//|                    Send trade signals via Telegram Bot API       |
//+------------------------------------------------------------------+
#ifndef TELEGRAM_ALERT_MQH
#define TELEGRAM_ALERT_MQH

//+------------------------------------------------------------------+
//| Telegram Alert Class                                              |
//+------------------------------------------------------------------+
class CTelegramAlert
{
private:
   string            m_bot_token;
   string            m_chat_id;
   string            m_base_url;
   bool              m_enabled;
   
   //--- Send raw message
   bool              SendRequest(string message);

public:
                     CTelegramAlert();
                    ~CTelegramAlert();
   
   //--- Initialization
   void              Init(string bot_token, string chat_id);
   void              Enable(bool enable)  { m_enabled = enable; }
   bool              IsEnabled()          { return m_enabled; }
   
   //--- Message types
   bool              SendStartupMessage(string symbol, string timeframe);
   bool              SendTradeAlert(string symbol, string direction, double entry, 
                                    double sl, double tp, double lot_size, 
                                    string kill_zone, string confluence);
   bool              SendSetupAlert(string symbol, string setup_info);
   bool              SendCustomMessage(string message);
   
   //--- Formatting helpers
   string            FormatPrice(double price, int digits);
   string            FormatTradeMessage(string symbol, string direction, double entry, 
                                        double sl, double tp, double lot_size, 
                                        string kill_zone, string confluence);
};

//+------------------------------------------------------------------+
//| Constructor                                                       |
//+------------------------------------------------------------------+
CTelegramAlert::CTelegramAlert()
{
   m_bot_token = "";
   m_chat_id = "";
   m_base_url = "";
   m_enabled = false;
}

//+------------------------------------------------------------------+
//| Destructor                                                        |
//+------------------------------------------------------------------+
CTelegramAlert::~CTelegramAlert() {}

//+------------------------------------------------------------------+
//| Initialize Telegram with bot token and chat ID                   |
//+------------------------------------------------------------------+
void CTelegramAlert::Init(string bot_token, string chat_id)
{
   m_bot_token = bot_token;
   m_chat_id = chat_id;
   m_base_url = "https://api.telegram.org/bot" + m_bot_token + "/sendMessage";
   m_enabled = (StringLen(bot_token) > 0 && StringLen(chat_id) > 0);
}

//+------------------------------------------------------------------+
//| Send HTTP request to Telegram API                                 |
//+------------------------------------------------------------------+
bool CTelegramAlert::SendRequest(string message)
{
   if(!m_enabled)
   {
      Print("[Telegram] Alerts disabled - no token/chat ID configured");
      return false;
   }
   
   //--- Build POST body
   string params = "chat_id=" + m_chat_id + "&parse_mode=HTML&text=" + message;
   
   //--- Prepare request
   char post_data[];
   char result[];
   string result_headers;
   
   StringToCharArray(params, post_data, 0, WHOLE_ARRAY, CP_UTF8);
   // Remove the null terminator that StringToCharArray adds
   ArrayResize(post_data, ArraySize(post_data) - 1);
   
   string headers = "Content-Type: application/x-www-form-urlencoded\r\n";
   
   //--- Send request (requires WebRequest allowed in MT5 settings)
   int timeout = 5000; // 5 second timeout
   int res = WebRequest("POST", m_base_url, headers, timeout, post_data, result, result_headers);
   
   if(res == -1)
   {
      int error = GetLastError();
      Print("[Telegram] WebRequest failed. Error: ", error);
      Print("[Telegram] Make sure to add https://api.telegram.org to allowed URLs");
      Print("[Telegram] Go to Tools -> Options -> Expert Advisors -> Allow WebRequest for listed URL");
      return false;
   }
   
   if(res != 200)
   {
      string response = CharArrayToString(result);
      Print("[Telegram] HTTP Error ", res, ": ", response);
      return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Send startup confirmation message                                 |
//+------------------------------------------------------------------+
bool CTelegramAlert::SendStartupMessage(string symbol, string timeframe)
{
   string msg = "🤖 <b>ICT 2022 Bot Started</b>\n\n";
   msg += "📊 Symbol: <b>" + symbol + "</b>\n";
   msg += "⏰ Timeframe: " + timeframe + "\n";
   msg += "📅 Time: " + TimeToString(TimeCurrent(), TIME_DATE|TIME_MINUTES) + "\n";
   msg += "✅ Monitoring for setups...\n";
   msg += "\n<i>Sweep → Break → Entry</i>";
   
   return SendRequest(msg);
}

//+------------------------------------------------------------------+
//| Send trade signal alert                                           |
//+------------------------------------------------------------------+
bool CTelegramAlert::SendTradeAlert(string symbol, string direction, double entry, 
                                     double sl, double tp, double lot_size, 
                                     string kill_zone, string confluence)
{
   string msg = FormatTradeMessage(symbol, direction, entry, sl, tp, lot_size, kill_zone, confluence);
   return SendRequest(msg);
}

//+------------------------------------------------------------------+
//| Send setup forming alert                                          |
//+------------------------------------------------------------------+
bool CTelegramAlert::SendSetupAlert(string symbol, string setup_info)
{
   string msg = "👁 <b>ICT Setup Forming</b>\n\n";
   msg += "📊 Symbol: <b>" + symbol + "</b>\n";
   msg += "📅 Time: " + TimeToString(TimeCurrent(), TIME_DATE|TIME_MINUTES) + "\n\n";
   msg += setup_info;
   
   return SendRequest(msg);
}

//+------------------------------------------------------------------+
//| Send custom message                                               |
//+------------------------------------------------------------------+
bool CTelegramAlert::SendCustomMessage(string message)
{
   return SendRequest(message);
}

//+------------------------------------------------------------------+
//| Format price to correct number of digits                         |
//+------------------------------------------------------------------+
string CTelegramAlert::FormatPrice(double price, int digits)
{
   return DoubleToString(price, digits);
}

//+------------------------------------------------------------------+
//| Format full trade alert message                                   |
//+------------------------------------------------------------------+
string CTelegramAlert::FormatTradeMessage(string symbol, string direction, double entry, 
                                           double sl, double tp, double lot_size, 
                                           string kill_zone, string confluence)
{
   int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
   
   //--- Direction emoji
   string dir_emoji = (direction == "BUY") ? "🟢" : "🔴";
   string dir_label = (direction == "BUY") ? "BUY (Long)" : "SELL (Short)";
   
   //--- Calculate RR ratio
   double risk = MathAbs(entry - sl);
   double reward = MathAbs(tp - entry);
   string rr = (risk > 0) ? DoubleToString(reward / risk, 1) : "N/A";
   
   //--- Calculate SL and TP in pips
   double pip_size = (digits == 5 || digits == 3) ? 
                     SymbolInfoDouble(symbol, SYMBOL_POINT) * 10 : 
                     SymbolInfoDouble(symbol, SYMBOL_POINT);
   double sl_pips = (pip_size > 0) ? MathAbs(entry - sl) / pip_size : 0;
   double tp_pips = (pip_size > 0) ? MathAbs(tp - entry) / pip_size : 0;
   
   //--- Build message
   string msg = dir_emoji + " <b>ICT TRADE SIGNAL</b> " + dir_emoji + "\n\n";
   msg += "📊 <b>" + symbol + "</b> | " + dir_label + "\n";
   msg += "━━━━━━━━━━━━━━━━━━\n";
   msg += "🎯 Entry: <b>" + FormatPrice(entry, digits) + "</b>\n";
   msg += "🛡 Stop Loss: <b>" + FormatPrice(sl, digits) + "</b> (" + DoubleToString(sl_pips, 1) + " pips)\n";
   msg += "💰 Take Profit: <b>" + FormatPrice(tp, digits) + "</b> (" + DoubleToString(tp_pips, 1) + " pips)\n";
   msg += "📏 Lot Size: <b>" + DoubleToString(lot_size, 2) + "</b>\n";
   msg += "📊 R:R = <b>1:" + rr + "</b>\n";
   msg += "━━━━━━━━━━━━━━━━━━\n";
   msg += "🕐 Kill Zone: <b>" + kill_zone + "</b>\n";
   msg += "🔗 Confluence: " + confluence + "\n";
   msg += "━━━━━━━━━━━━━━━━━━\n";
   msg += "📅 " + TimeToString(TimeCurrent(), TIME_DATE|TIME_MINUTES) + "\n";
   msg += "\n<i>⚠️ Semi-Auto: Verify and place manually</i>";
   
   return msg;
}

#endif // TELEGRAM_ALERT_MQH
