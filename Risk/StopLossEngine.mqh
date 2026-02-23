#ifndef __ASA_STOPLOSS_ENGINE_MQH__
#define __ASA_STOPLOSS_ENGINE_MQH__

//+------------------------------------------------------------------+
//| StopLossEngine V1 (Structure-based)                              |
//| Uses provided swing levels directly without internal fixed buffer.|
//+------------------------------------------------------------------+
class CStopLossEngine
  {
public:
   double            StopLossPrice;
   double            RiskDistancePoints;

   CStopLossEngine()
     {
      StopLossPrice=0.0;
      RiskDistancePoints=0.0;
     }

   // Inputs:
   // - entryPrice
   // - lastSwingLow   (already adjusted externally if needed)
   // - lastSwingHigh  (already adjusted externally if needed)
   // - isBuy
   // Logic:
   // - BUY  => use provided swing low directly
   // - SELL => use provided swing high directly
   // Safety:
   // - BUY SL must remain below entry
   // - SELL SL must remain above entry
   double Calculate(const double entryPrice,
                    const double lastSwingLow,
                    const double lastSwingHigh,
                    const bool isBuy)
     {
      double proposedSL=isBuy ? lastSwingLow : lastSwingHigh;

      // Minimum safety direction check only (no fixed-distance constants).
      if(isBuy && proposedSL>=entryPrice)
         proposedSL=entryPrice-_Point;
      else if(!isBuy && proposedSL<=entryPrice)
         proposedSL=entryPrice+_Point;

      StopLossPrice=proposedSL;
      RiskDistancePoints=MathAbs(entryPrice-StopLossPrice)/_Point;

      return StopLossPrice;
     }
  };

#endif // __ASA_STOPLOSS_ENGINE_MQH__
