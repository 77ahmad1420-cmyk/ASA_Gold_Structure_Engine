#property strict

#include "Core/SwingEngine.mqh"
#include "Core/StructureEngine.mqh"
#include "Core/BreakEngine.mqh"
#include "Core/MomentumEngine.mqh"
#include "Core/ScoreEngine.mqh"
#include "Core/AdaptiveEngine.mqh"
#include "Risk/StopLossEngine.mqh"
#include "Risk/TakeProfitEngine.mqh"
#include "UI/DashboardEngine.mqh"
#include "UI/SignalRenderer.mqh"

CSwingEngine      gSwing;
CStructureEngine  gStructure;
CBreakEngine      gBreak;
CMomentumEngine   gMomentum;
CScoreEngine      gScore;
CStopLossEngine   gStopLoss;
CTakeProfitEngine gTakeProfit;
CSignalRenderer   gSignalRenderer;

int               gATRHandle=INVALID_HANDLE;
int               gHTFEMA50Handle=INVALID_HANDLE;
ENUM_TIMEFRAMES   gScoreHTF=PERIOD_H1;

double            gLastSL=0.0;
double            gLastTP=0.0;
bool              gBuySignal=false;
bool              gSellSignal=false;
static int        gLastSignalBar=-1;
static datetime   gLastClosedBarTime=0;
string            gLastScoreClass="Weak";
double            gAdaptiveScoreThreshold=70.0;
double            gDynamicSLBufferPrice=0.0;

int OnInit()
  {
   gSwing.ConfigureByTimeframe((ENUM_TIMEFRAMES)_Period);

   // PHASE 1: ATR handle is created once in OnInit.
   gATRHandle=iATR(_Symbol,_Period,14);
   if(gATRHandle==INVALID_HANDLE)
      return(INIT_FAILED);

   // Dynamic scoring HTF EMA50 setup: H1 for <=M15, else H4.
   gScoreHTF=((ENUM_TIMEFRAMES)_Period<=PERIOD_M15) ? PERIOD_H1 : PERIOD_H4;
   gHTFEMA50Handle=iMA(_Symbol,gScoreHTF,50,0,MODE_EMA,PRICE_CLOSE);
   if(gHTFEMA50Handle==INVALID_HANDLE)
      return(INIT_FAILED);

   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   // PHASE 1: release ATR handle at deinitialization.
   if(gATRHandle!=INVALID_HANDLE)
     {
      IndicatorRelease(gATRHandle);
      gATRHandle=INVALID_HANDLE;
     }

   if(gHTFEMA50Handle!=INVALID_HANDLE)
     {
      IndicatorRelease(gHTFEMA50Handle);
      gHTFEMA50Handle=INVALID_HANDLE;
     }
  }

int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
  {
   if(rates_total<10)
      return(rates_total);

   // Anti-repeat reset on new closed bar.
   if(gLastClosedBarTime!=time[1])
     {
      gLastClosedBarTime=time[1];
      gLastSignalBar=-1;
     }

   static double atr[];
   ArrayResize(atr,rates_total);

   // PHASE 1: only CopyBuffer in OnCalculate, no handle recreation.
   if(gATRHandle==INVALID_HANDLE)
      return(prev_calculated);

   int copied=CopyBuffer(gATRHandle,0,0,rates_total,atr);
   if(copied<=0)
      return(prev_calculated);

   gSwing.Update(rates_total,prev_calculated,high,low,atr);
   gStructure.Update(gSwing);

   // PHASE 2: integrate BreakEngine from structure context.
   if(gStructure.LastBreakType!=BREAK_EVENT_NONE)
     {
      double levelPrice=0.0;
      bool isBullBreak=true;

      if(gStructure.CurrentStructureState==STRUCTURE_UPTREND)
        {
         levelPrice=gSwing.lastSwingHighPrice;
         isBullBreak=true;
        }
      else if(gStructure.CurrentStructureState==STRUCTURE_DOWNTREND)
        {
         levelPrice=gSwing.lastSwingLowPrice;
         isBullBreak=false;
        }

      if(levelPrice>0.0)
         gBreak.Evaluate(levelPrice,isBullBreak,open[1],close[1],high[1],low[1]);
     }
   else
     {
      gBreak.BreakType=BREAK_NONE;
      gBreak.BreakStrengthScore=0.0;
     }

   gMomentum.Calculate(open[1],close[1],high[1],low[1],open[2],close[2],high[2],low[2],atr[1],atr[2]);

   // Dynamic score integration.
   double htfScore=10.0;
   if(gHTFEMA50Handle!=INVALID_HANDLE && rates_total>2)
     {
      double htfEMA[1];
      double htfClose[1];
      ArraySetAsSeries(htfEMA,true);
      ArraySetAsSeries(htfClose,true);

      const int emaCopied=CopyBuffer(gHTFEMA50Handle,0,1,1,htfEMA);
      const int closeCopied=CopyClose(_Symbol,gScoreHTF,1,1,htfClose);

      if(emaCopied>0 && closeCopied>0)
        {
         const bool htfBull=(htfClose[0]>htfEMA[0]);

         if(gStructure.CurrentStructureState==STRUCTURE_RANGE || gStructure.CurrentStructureState==STRUCTURE_UNDEFINED)
            htfScore=10.0;
         else if((gStructure.CurrentStructureState==STRUCTURE_UPTREND && htfBull) ||
                 (gStructure.CurrentStructureState==STRUCTURE_DOWNTREND && !htfBull))
            htfScore=25.0;
         else
            htfScore=0.0;
        }
     }

   double structureScore=5.0;
   if(gStructure.LastLegLabel=="HH/HL" || gStructure.LastLegLabel=="LH/LL")
      structureScore=25.0;
   else if(gStructure.LastLegLabel=="HH" || gStructure.LastLegLabel=="LL")
      structureScore=15.0;
   else if(gStructure.LastLegLabel=="RANGE" || gStructure.LastLegLabel=="SEQ")
      structureScore=5.0;

   const double breakScore=MathMin(gBreak.BreakStrengthScore,20.0);
   const double momentumScore=MathMin(gMomentum.MomentumScore,20.0);
   const double swingScore=MathMin(gSwing.swingStrengthScore,10.0);

   gScore.Calculate(htfScore,
                    structureScore,
                    breakScore,
                    momentumScore,
                    swingScore);

   // Store class for future UI usage.
   gLastScoreClass=gScore.ScoreClass;

   // PHASE 3: basic signal logic layer with anti-repeat + score filter.
   const bool rawBuySignal=(gStructure.CurrentStructureState==STRUCTURE_UPTREND &&
                            gStructure.LastBreakType==BREAK_EVENT_BOS &&
                            gBreak.BreakType==BREAK_TRUE &&
                            gMomentum.MomentumScore>60.0);

   const bool rawSellSignal=(gStructure.CurrentStructureState==STRUCTURE_DOWNTREND &&
                             gStructure.LastBreakType==BREAK_EVENT_BOS &&
                             gBreak.BreakType==BREAK_TRUE &&
                             gMomentum.MomentumScore>60.0);

   double adaptiveThreshold=70.0;

   if(gStructure.CurrentStructureState==STRUCTURE_UPTREND ||
      gStructure.CurrentStructureState==STRUCTURE_DOWNTREND)
      adaptiveThreshold=65.0;
   else if(gStructure.CurrentStructureState==STRUCTURE_RANGE)
      adaptiveThreshold=80.0;
   else
      adaptiveThreshold=75.0;

   // Store for future dashboard display.
   gAdaptiveScoreThreshold=adaptiveThreshold;

   const bool scorePass=(gScore.TotalScore>=adaptiveThreshold);
   const bool signalNotProcessedForBar=(gLastSignalBar!=1);

   gBuySignal=(rawBuySignal && scorePass && signalNotProcessedForBar);
   gSellSignal=(rawSellSignal && scorePass && signalNotProcessedForBar);

   // PHASE 4: stop-loss and take-profit mapping for first signal per closed bar only.
   if((gBuySignal || gSellSignal) && signalNotProcessedForBar)
     {
      const double entryPrice=close[1];
      const bool isBuy=gBuySignal;

      // Adaptive StopLoss buffer from ATR by structure regime.
      double atrSLMultiplier=1.5;
      if(gStructure.CurrentStructureState==STRUCTURE_UPTREND ||
         gStructure.CurrentStructureState==STRUCTURE_DOWNTREND)
         atrSLMultiplier=1.2;
      else if(gStructure.CurrentStructureState==STRUCTURE_RANGE)
         atrSLMultiplier=1.8;

      const double dynamicBufferPrice=atr[1]*atrSLMultiplier;
      gDynamicSLBufferPrice=dynamicBufferPrice; // future dashboard usage

      const double adjustedSwingLow=gSwing.lastSwingLowPrice-dynamicBufferPrice;
      const double adjustedSwingHigh=gSwing.lastSwingHighPrice+dynamicBufferPrice;

      const double sl=gStopLoss.Calculate(entryPrice,
                                          adjustedSwingLow,
                                          adjustedSwingHigh,
                                          isBuy);

      const double rrDistancePrice=(gStopLoss.RiskDistancePoints*2.0)*_Point;
      const double rrTarget=isBuy ? (entryPrice+rrDistancePrice) : (entryPrice-rrDistancePrice);

      const double tp=gTakeProfit.Calculate(TP_RR,rrTarget,rrTarget);

      gLastSL=sl;
      gLastTP=tp;

      // Alert integration (anti-repeat inherited from signal execution block guard).
      if(isBuy)
         Alert("ASA BUY Signal on ",_Symbol," at ",DoubleToString(close[1],_Digits));
      else
         Alert("ASA SELL Signal on ",_Symbol," at ",DoubleToString(close[1],_Digits));

      // PHASE 5: modular rendering (no dashboard).
      const string barKey=IntegerToString((long)time[1]);
      const string sideTag=isBuy ? "BUY" : "SELL";

      const string arrowName="ASA_SIG_"+sideTag+"_"+barKey;
      const string slName="ASA_SL_"+barKey;
      const string tpName="ASA_TP_"+barKey;

      gSignalRenderer.DrawSignalArrow(arrowName,time[1],close[1],isBuy);
      gSignalRenderer.DrawHorizontalLevel(slName,gLastSL,clrOrangeRed,STYLE_DASHDOT);
      gSignalRenderer.DrawHorizontalLevel(tpName,gLastTP,clrDeepSkyBlue,STYLE_DASH);

      // Mark signal as processed for current closed bar index (1).
      gLastSignalBar=1;
     }

   return(rates_total);
  }
