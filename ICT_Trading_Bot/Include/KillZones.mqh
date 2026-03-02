//+------------------------------------------------------------------+
//|                                               KillZones.mqh      |
//|                         ICT 2022 Trading Bot - Kill Zones        |
//|                    London, New York, London Close Sessions        |
//+------------------------------------------------------------------+
#ifndef KILL_ZONES_MQH
#define KILL_ZONES_MQH

//--- Kill Zone identifiers
enum ENUM_KILL_ZONE
{
   KZ_NONE,           // Outside all kill zones
   KZ_LONDON,         // London Open Kill Zone
   KZ_NEW_YORK,       // New York Kill Zone
   KZ_LONDON_CLOSE    // London Close Kill Zone
};

//+------------------------------------------------------------------+
//| Kill Zone Manager Class                                           |
//+------------------------------------------------------------------+
class CKillZones
{
private:
   int               m_gmt_offset;        // Broker GMT offset in hours
   
   //--- Kill Zone times (in EST hours, 24h format)
   int               m_london_start;       // Default: 2 (02:00 EST)
   int               m_london_end;         // Default: 5 (05:00 EST)
   int               m_ny_start;           // Default: 7 (07:00 EST)
   int               m_ny_end;             // Default: 10 (10:00 EST)
   int               m_london_close_start; // Default: 10 (10:00 EST)
   int               m_london_close_end;   // Default: 12 (12:00 EST)
   
   //--- Convert EST hour to broker time hour
   int               ESTToBrokerHour(int est_hour);

public:
                     CKillZones();
                    ~CKillZones();
   
   //--- Initialization
   void              Init(int gmt_offset = 2);
   
   //--- Custom kill zone times (EST)
   void              SetLondonKZ(int start_hour, int end_hour);
   void              SetNewYorkKZ(int start_hour, int end_hour);
   void              SetLondonCloseKZ(int start_hour, int end_hour);
   
   //--- Queries
   bool              IsInKillZone();
   ENUM_KILL_ZONE    GetCurrentKillZone();
   bool              IsInKillZone(ENUM_KILL_ZONE kz);
   string            KillZoneToString(ENUM_KILL_ZONE kz);
   string            GetCurrentKillZoneString();
   
   //--- Time info
   int               GetBrokerHour();
   int               GetESTHour();
};

//+------------------------------------------------------------------+
//| Constructor                                                       |
//+------------------------------------------------------------------+
CKillZones::CKillZones()
{
   m_gmt_offset = 2;
   
   //--- Default EST times
   m_london_start = 2;
   m_london_end = 5;
   m_ny_start = 7;
   m_ny_end = 10;
   m_london_close_start = 10;
   m_london_close_end = 12;
}

//+------------------------------------------------------------------+
//| Destructor                                                        |
//+------------------------------------------------------------------+
CKillZones::~CKillZones() {}

//+------------------------------------------------------------------+
//| Initialize with broker GMT offset                                 |
//+------------------------------------------------------------------+
void CKillZones::Init(int gmt_offset)
{
   m_gmt_offset = gmt_offset;
}

//+------------------------------------------------------------------+
//| Set London Kill Zone times (EST)                                  |
//+------------------------------------------------------------------+
void CKillZones::SetLondonKZ(int start_hour, int end_hour)
{
   m_london_start = start_hour;
   m_london_end = end_hour;
}

//+------------------------------------------------------------------+
//| Set New York Kill Zone times (EST)                                |
//+------------------------------------------------------------------+
void CKillZones::SetNewYorkKZ(int start_hour, int end_hour)
{
   m_ny_start = start_hour;
   m_ny_end = end_hour;
}

//+------------------------------------------------------------------+
//| Set London Close Kill Zone times (EST)                            |
//+------------------------------------------------------------------+
void CKillZones::SetLondonCloseKZ(int start_hour, int end_hour)
{
   m_london_close_start = start_hour;
   m_london_close_end = end_hour;
}

//+------------------------------------------------------------------+
//| Convert EST hour to broker time hour                              |
//+------------------------------------------------------------------+
int CKillZones::ESTToBrokerHour(int est_hour)
{
   //--- EST = GMT-5, so broker_hour = est_hour + 5 + gmt_offset
   int broker_hour = est_hour + 5 + m_gmt_offset;
   if(broker_hour >= 24) broker_hour -= 24;
   if(broker_hour < 0) broker_hour += 24;
   return broker_hour;
}

//+------------------------------------------------------------------+
//| Get current broker hour                                           |
//+------------------------------------------------------------------+
int CKillZones::GetBrokerHour()
{
   MqlDateTime dt;
   TimeCurrent(dt);
   return dt.hour;
}

//+------------------------------------------------------------------+
//| Get current EST hour                                              |
//+------------------------------------------------------------------+
int CKillZones::GetESTHour()
{
   int broker_hour = GetBrokerHour();
   //--- EST = broker_hour - gmt_offset - 5
   int est_hour = broker_hour - m_gmt_offset - 5;
   if(est_hour < 0) est_hour += 24;
   if(est_hour >= 24) est_hour -= 24;
   return est_hour;
}

//+------------------------------------------------------------------+
//| Check if currently in any kill zone                               |
//+------------------------------------------------------------------+
bool CKillZones::IsInKillZone()
{
   return GetCurrentKillZone() != KZ_NONE;
}

//+------------------------------------------------------------------+
//| Get current kill zone                                             |
//+------------------------------------------------------------------+
ENUM_KILL_ZONE CKillZones::GetCurrentKillZone()
{
   int broker_hour = GetBrokerHour();
   
   //--- Check London
   int lon_start = ESTToBrokerHour(m_london_start);
   int lon_end = ESTToBrokerHour(m_london_end);
   if(lon_start <= lon_end)
   {
      if(broker_hour >= lon_start && broker_hour < lon_end)
         return KZ_LONDON;
   }
   else // Wraps around midnight
   {
      if(broker_hour >= lon_start || broker_hour < lon_end)
         return KZ_LONDON;
   }
   
   //--- Check New York
   int ny_start = ESTToBrokerHour(m_ny_start);
   int ny_end = ESTToBrokerHour(m_ny_end);
   if(ny_start <= ny_end)
   {
      if(broker_hour >= ny_start && broker_hour < ny_end)
         return KZ_NEW_YORK;
   }
   else
   {
      if(broker_hour >= ny_start || broker_hour < ny_end)
         return KZ_NEW_YORK;
   }
   
   //--- Check London Close
   int lc_start = ESTToBrokerHour(m_london_close_start);
   int lc_end = ESTToBrokerHour(m_london_close_end);
   if(lc_start <= lc_end)
   {
      if(broker_hour >= lc_start && broker_hour < lc_end)
         return KZ_LONDON_CLOSE;
   }
   else
   {
      if(broker_hour >= lc_start || broker_hour < lc_end)
         return KZ_LONDON_CLOSE;
   }
   
   return KZ_NONE;
}

//+------------------------------------------------------------------+
//| Check if in a specific kill zone                                  |
//+------------------------------------------------------------------+
bool CKillZones::IsInKillZone(ENUM_KILL_ZONE kz)
{
   return GetCurrentKillZone() == kz;
}

//+------------------------------------------------------------------+
//| Kill zone to string                                               |
//+------------------------------------------------------------------+
string CKillZones::KillZoneToString(ENUM_KILL_ZONE kz)
{
   switch(kz)
   {
      case KZ_LONDON:       return "London Open";
      case KZ_NEW_YORK:     return "New York";
      case KZ_LONDON_CLOSE: return "London Close";
      default:              return "No Kill Zone";
   }
}

//+------------------------------------------------------------------+
//| Get current kill zone as string                                   |
//+------------------------------------------------------------------+
string CKillZones::GetCurrentKillZoneString()
{
   return KillZoneToString(GetCurrentKillZone());
}

#endif // KILL_ZONES_MQH
