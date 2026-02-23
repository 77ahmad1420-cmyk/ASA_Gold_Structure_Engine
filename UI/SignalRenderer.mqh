#ifndef __ASA_SIGNAL_RENDERER_MQH__
#define __ASA_SIGNAL_RENDERER_MQH__

//+------------------------------------------------------------------+
//| SignalRenderer V1                                                 |
//| Draws signal arrows and risk levels with idempotent object names.|
//+------------------------------------------------------------------+
class CSignalRenderer
  {
private:
   bool ObjectExists(const string name) const
     {
      return (ObjectFind(0,name)>=0);
     }

public:
   bool DrawSignalArrow(const string name,
                        const datetime t,
                        const double price,
                        const bool isBuy) const
     {
      if(ObjectExists(name))
         return false;

      if(!ObjectCreate(0,name,OBJ_ARROW,0,t,price))
         return false;

      ObjectSetInteger(0,name,OBJPROP_ARROWCODE,isBuy ? 233 : 234);
      ObjectSetInteger(0,name,OBJPROP_COLOR,isBuy ? clrLime : clrTomato);
      ObjectSetInteger(0,name,OBJPROP_WIDTH,2);
      return true;
     }

   bool DrawHorizontalLevel(const string name,
                            const double price,
                            const color clr,
                            const ENUM_LINE_STYLE style=STYLE_DASH) const
     {
      if(ObjectExists(name))
         return false;

      if(!ObjectCreate(0,name,OBJ_HLINE,0,0,price))
         return false;

      ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
      ObjectSetInteger(0,name,OBJPROP_STYLE,style);
      ObjectSetInteger(0,name,OBJPROP_WIDTH,1);
      return true;
     }
  };

#endif // __ASA_SIGNAL_RENDERER_MQH__
