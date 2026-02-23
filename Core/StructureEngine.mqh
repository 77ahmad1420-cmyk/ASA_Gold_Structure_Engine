#ifndef __ASA_STRUCTURE_ENGINE_MQH__
#define __ASA_STRUCTURE_ENGINE_MQH__

#include "SwingEngine.mqh"

enum ENUM_STRUCTURE_STATE
  {
   STRUCTURE_UNDEFINED=0,
   STRUCTURE_UPTREND,
   STRUCTURE_DOWNTREND,
   STRUCTURE_RANGE
  };

enum ENUM_BREAK_EVENT
  {
   BREAK_EVENT_NONE=0,
   BREAK_EVENT_BOS,
   BREAK_EVENT_CHOCH
  };

enum ENUM_SWING_POINT_TYPE
  {
   SWING_POINT_NONE=0,
   SWING_POINT_HIGH,
   SWING_POINT_LOW
  };

struct SSwingPoint
  {
   ENUM_SWING_POINT_TYPE type;
   int               index;
   double            price;
  };

//+------------------------------------------------------------------+
//| StructureEngine V1 (Sequence-based)                              |
//| Uses chronological swing sequence instead of direct comparison.   |
//+------------------------------------------------------------------+
class CStructureEngine
  {
private:
   SSwingPoint       m_points[8];
   int               m_count;
   int               m_lastProcessedHighIndex;
   int               m_lastProcessedLowIndex;

   void ResetPoints()
     {
      m_count=0;
      for(int i=0;i<ArraySize(m_points);i++)
        {
         m_points[i].type=SWING_POINT_NONE;
         m_points[i].index=-1;
         m_points[i].price=0.0;
        }
     }

   void PushPoint(const ENUM_SWING_POINT_TYPE type,const int index,const double price)
     {
      if(index<0)
         return;

      if(m_count>0)
        {
         SSwingPoint last=m_points[m_count-1];

         // Never duplicate same confirmed index.
         if(last.index==index)
            return;

         // Maintain strict chronological sequence.
         if(index<last.index)
            return;

         // If the same type comes consecutively, keep the newer confirmed one.
         if(last.type==type)
           {
            m_points[m_count-1].index=index;
            m_points[m_count-1].price=price;
            return;
           }
        }

      if(m_count<ArraySize(m_points))
        {
         m_points[m_count].type=type;
         m_points[m_count].index=index;
         m_points[m_count].price=price;
         m_count++;
        }
      else
        {
         for(int i=1;i<ArraySize(m_points);i++)
            m_points[i-1]=m_points[i];

         m_points[ArraySize(m_points)-1].type=type;
         m_points[ArraySize(m_points)-1].index=index;
         m_points[ArraySize(m_points)-1].price=price;
        }
     }

   ENUM_SWING_POINT_TYPE GetLatestType() const
     {
      if(m_count<=0)
         return SWING_POINT_NONE;
      return m_points[m_count-1].type;
     }

   bool FindLastTwo(const ENUM_SWING_POINT_TYPE type,SSwingPoint &older,SSwingPoint &latest) const
     {
      int found=0;
      for(int i=m_count-1;i>=0;i--)
        {
         if(m_points[i].type!=type)
            continue;

         if(found==0)
           {
            latest=m_points[i];
            found++;
           }
         else
           {
            older=m_points[i];
            return true;
           }
        }
      return false;
     }

   bool SequenceAlternates() const
     {
      if(m_count<4)
         return false;

      for(int i=m_count-1;i>m_count-4;i--)
        {
         if(i-1<0)
            return false;
         if(m_points[i].type==m_points[i-1].type)
            return false;
        }
      return true;
     }

public:
   ENUM_STRUCTURE_STATE CurrentStructureState;
   ENUM_BREAK_EVENT  LastBreakType;
   string            LastLegLabel;

   CStructureEngine()
     {
      ResetPoints();
      m_lastProcessedHighIndex=-1;
      m_lastProcessedLowIndex=-1;
      CurrentStructureState=STRUCTURE_UNDEFINED;
      LastBreakType=BREAK_EVENT_NONE;
      LastLegLabel="N/A";
     }

   bool Update(const CSwingEngine &swing)
     {
      if(swing.lastSwingHighIndex<0 && swing.lastSwingLowIndex<0)
         return false;

      LastBreakType=BREAK_EVENT_NONE;

      bool hasNewHigh=(swing.lastSwingHighIndex>=0 && swing.lastSwingHighIndex>m_lastProcessedHighIndex);
      bool hasNewLow=(swing.lastSwingLowIndex>=0 && swing.lastSwingLowIndex>m_lastProcessedLowIndex);

      if(!hasNewHigh && !hasNewLow)
         return false;

      // Push in strict chronological order when both appear updated.
      if(hasNewHigh && hasNewLow)
        {
         if(swing.lastSwingHighIndex<swing.lastSwingLowIndex)
           {
            PushPoint(SWING_POINT_HIGH,swing.lastSwingHighIndex,swing.lastSwingHighPrice);
            PushPoint(SWING_POINT_LOW,swing.lastSwingLowIndex,swing.lastSwingLowPrice);
           }
         else
           {
            PushPoint(SWING_POINT_LOW,swing.lastSwingLowIndex,swing.lastSwingLowPrice);
            PushPoint(SWING_POINT_HIGH,swing.lastSwingHighIndex,swing.lastSwingHighPrice);
           }
        }
      else if(hasNewHigh)
        {
         PushPoint(SWING_POINT_HIGH,swing.lastSwingHighIndex,swing.lastSwingHighPrice);
        }
      else if(hasNewLow)
        {
         PushPoint(SWING_POINT_LOW,swing.lastSwingLowIndex,swing.lastSwingLowPrice);
        }

      m_lastProcessedHighIndex=MathMax(m_lastProcessedHighIndex,swing.lastSwingHighIndex);
      m_lastProcessedLowIndex=MathMax(m_lastProcessedLowIndex,swing.lastSwingLowIndex);

      ENUM_SWING_POINT_TYPE latestType=GetLatestType();

      SSwingPoint prevHigh,lastHigh;
      SSwingPoint prevLow,lastLow;
      bool has2Highs=FindLastTwo(SWING_POINT_HIGH,prevHigh,lastHigh);
      bool has2Lows=FindLastTwo(SWING_POINT_LOW,prevLow,lastLow);

      bool highBroken=(latestType==SWING_POINT_HIGH) && has2Highs && (lastHigh.price>prevHigh.price);
      bool lowBroken=(latestType==SWING_POINT_LOW) && has2Lows && (lastLow.price<prevLow.price);

      // Labels reflect the latest confirmed swing leg in sequence context.
      if(latestType==SWING_POINT_HIGH && has2Highs)
         LastLegLabel=highBroken ? "HH" : "LH";
      else if(latestType==SWING_POINT_LOW && has2Lows)
         LastLegLabel=lowBroken ? "LL" : "HL";
      else
         LastLegLabel="SEQ";

      // Require alternating sequence before confirming structure events.
      if(!SequenceAlternates())
        {
         if(CurrentStructureState==STRUCTURE_UNDEFINED)
            CurrentStructureState=STRUCTURE_RANGE;
         return true;
        }

      // BOS: continuation break of current structural side.
      // CHoCH: opposite side violation against current trend.
      if(CurrentStructureState==STRUCTURE_UPTREND)
        {
         if(lowBroken)
           {
            LastBreakType=BREAK_EVENT_CHOCH;
            CurrentStructureState=STRUCTURE_DOWNTREND;
           }
         else if(highBroken)
           {
            LastBreakType=BREAK_EVENT_BOS;
            CurrentStructureState=STRUCTURE_UPTREND;
           }
        }
      else if(CurrentStructureState==STRUCTURE_DOWNTREND)
        {
         if(highBroken)
           {
            LastBreakType=BREAK_EVENT_CHOCH;
            CurrentStructureState=STRUCTURE_UPTREND;
           }
         else if(lowBroken)
           {
            LastBreakType=BREAK_EVENT_BOS;
            CurrentStructureState=STRUCTURE_DOWNTREND;
           }
        }
      else
        {
         // Bootstrap trend only after both sides are structurally resolved.
         if(highBroken && !lowBroken)
           {
            CurrentStructureState=STRUCTURE_UPTREND;
            LastBreakType=BREAK_EVENT_BOS;
           }
         else if(lowBroken && !highBroken)
           {
            CurrentStructureState=STRUCTURE_DOWNTREND;
            LastBreakType=BREAK_EVENT_BOS;
           }
         else
           {
            CurrentStructureState=STRUCTURE_RANGE;
           }
        }

      return true;
     }
  };

#endif // __ASA_STRUCTURE_ENGINE_MQH__
