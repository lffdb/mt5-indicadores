//+------------------------------------------------------------------+
//|                                          RiskLotCalculator.mq5   |
//|                    Risk Lot Calculator - Estilo Position Sizer   |
//+------------------------------------------------------------------+
#property copyright "Risk Lot Calculator"
#property version   "3.02"
#property description "Calculadora visual de risco - Estilo painel clássico"
#property indicator_chart_window
#property indicator_plots 0

//--- Parâmetros de entrada
input double InpRiskUSD = 100.0;   // Valor do risco (USD)

//--- Nomes dos objetos
#define OBJ_SL          "RLC_SL_Line"
#define OBJ_PIPS_LBL    "RLC_Pips_Lbl"
#define OBJ_PANEL_BG    "RLC_Panel_Bg"

#define OBJ_LBL_RISK    "RLC_Lbl_Risk"
#define OBJ_EDIT_RISK   "RLC_Edit_Risk"

#define OBJ_LBL_LOT     "RLC_Lbl_Lot"
#define OBJ_EDIT_LOT    "RLC_Edit_Lot"

#define OBJ_BTN_TOGGLE  "RLC_Btn_Toggle"

//--- Cores
#define CLR_PANEL_BG    C'240,240,240'
#define CLR_PANEL_BRD   C'160,160,160'
#define CLR_TEXT        C'20,20,20'
#define CLR_INPUT_BG    C'255,255,255'
#define CLR_LOT_TEXT    C'20,20,20'
#define CLR_SL_LINE     C'200,50,50'
#define CLR_PIPS_TEXT   C'50,50,50'

//--- Globais (DEVEM vir antes de qualquer função que as use)
double g_riskUSD = 100.0;
int    g_dir     = 0;
double g_entry   = 0.0;
double g_sl      = 0.0;
double g_lots    = 0.0;
double g_riskEst = 0.0;
string g_status  = "";
bool   g_linesVisible = true;

//+------------------------------------------------------------------+
//| Nome da variável global que persiste o risco por gráfico         |
//+------------------------------------------------------------------+
string RiskGVName()
{
   return "RLC_Risk_" + IntegerToString(ChartID());
}

//+------------------------------------------------------------------+
//| OnInit                                                           |
//+------------------------------------------------------------------+
int OnInit()
{
   //--- Restaura o risco persistido (se existir) ou usa o input
   string gvName = RiskGVName();
   if(GlobalVariableCheck(gvName))
      g_riskUSD = GlobalVariableGet(gvName);
   else
      g_riskUSD = InpRiskUSD;

   if(g_riskUSD <= 0.0)
   {
      g_riskUSD = InpRiskUSD;
      if(g_riskUSD <= 0.0) g_riskUSD = 100.0;
   }
   GlobalVariableSet(gvName, g_riskUSD);

   //--- Restaura o estado de visibilidade a partir da linha existente
   if(ObjectFind(0, OBJ_SL) >= 0)
   {
      long tf = ObjectGetInteger(0, OBJ_SL, OBJPROP_TIMEFRAMES);
      g_linesVisible = (tf != OBJ_NO_PERIODS);
   }

   CreateSLLine();
   CreatePipsLabel();
   CreatePanelUI();

   ApplyLinesVisibility();
   UpdateAll();
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| OnDeinit                                                         |
//| Só apaga os objetos quando o indicador é realmente REMOVIDO.    |
//| Em troca de timeframe/símbolo (REASON_CHARTCHANGE), preserva.   |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   if(reason == REASON_REMOVE)
   {
      ObjectsDeleteAll(0, "RLC_");
      GlobalVariableDel(RiskGVName());
   }
   ChartRedraw();
}

//+------------------------------------------------------------------+
//| OnCalculate                                                      |
//+------------------------------------------------------------------+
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
   if(ObjectFind(0, OBJ_SL) < 0)         CreateSLLine();
   if(ObjectFind(0, OBJ_PIPS_LBL) < 0)   CreatePipsLabel();
   if(ObjectFind(0, OBJ_PANEL_BG) < 0)   CreatePanelUI();

   UpdateAll();
   return rates_total;
}

//+------------------------------------------------------------------+
//| OnChartEvent                                                     |
//+------------------------------------------------------------------+
void OnChartEvent(const int id,
                  const long   &lparam,
                  const double &dparam,
                  const string &sparam)
{
   // 1. Arrastar a linha de SL
   if(id == CHARTEVENT_OBJECT_DRAG)
   {
      if(sparam == OBJ_SL)
         UpdateAll();
   }
   // 2. Editar o campo de Risco
   else if(id == CHARTEVENT_OBJECT_ENDEDIT)
   {
      if(sparam == OBJ_EDIT_RISK)
      {
         string txt = ObjectGetString(0, OBJ_EDIT_RISK, OBJPROP_TEXT);
         StringTrimLeft(txt);
         StringTrimRight(txt);
         double v = StringToDouble(txt);
         if(v > 0.0)
         {
            g_riskUSD = v;
            GlobalVariableSet(RiskGVName(), v);   // persiste entre timeframes
            ObjectSetString(0, OBJ_EDIT_RISK, OBJPROP_TEXT, DoubleToString(v, 2));
         }
         else
         {
            ObjectSetString(0, OBJ_EDIT_RISK, OBJPROP_TEXT, DoubleToString(g_riskUSD, 2));
         }
         UpdateAll();
      }
   }
   // 3. Clicar no botão Mostrar/Ocultar
   else if(id == CHARTEVENT_OBJECT_CLICK)
   {
      if(sparam == OBJ_BTN_TOGGLE)
      {
         g_linesVisible = !g_linesVisible;
         ApplyLinesVisibility();
         ObjectSetInteger(0, OBJ_BTN_TOGGLE, OBJPROP_STATE, false);
         ChartRedraw();
      }
   }
   // 4. Redimensionamento do gráfico
   else if(id == CHARTEVENT_CHART_CHANGE)
   {
      UpdatePipsPosition();
   }
}

//+------------------------------------------------------------------+
//| Aplica o estado atual de visibilidade aos objetos                |
//+------------------------------------------------------------------+
void ApplyLinesVisibility()
{
   ObjectSetInteger(0, OBJ_SL,       OBJPROP_TIMEFRAMES, g_linesVisible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);
   ObjectSetInteger(0, OBJ_PIPS_LBL, OBJPROP_TIMEFRAMES, g_linesVisible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);

   if(ObjectFind(0, OBJ_BTN_TOGGLE) >= 0)
      ObjectSetString(0, OBJ_BTN_TOGGLE, OBJPROP_TEXT, g_linesVisible ? "Hide lines" : "Show lines");
}

//+------------------------------------------------------------------+
//| Cria a linha de Stop Loss                                        |
//+------------------------------------------------------------------+
void CreateSLLine()
{
   if(ObjectFind(0, OBJ_SL) >= 0) return;

   double bid   = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double defSL = bid - 50.0 * _Point;
   if(defSL <= 0.0) defSL = bid * 0.99;

   ObjectCreate(0, OBJ_SL, OBJ_HLINE, 0, 0, defSL);
   ObjectSetInteger(0, OBJ_SL, OBJPROP_COLOR,      CLR_SL_LINE);
   ObjectSetInteger(0, OBJ_SL, OBJPROP_WIDTH,      1);
   ObjectSetInteger(0, OBJ_SL, OBJPROP_STYLE,      STYLE_SOLID);
   ObjectSetInteger(0, OBJ_SL, OBJPROP_SELECTABLE, true);
   ObjectSetInteger(0, OBJ_SL, OBJPROP_HIDDEN,     true);
   ObjectSetInteger(0, OBJ_SL, OBJPROP_BACK,       false);
   ObjectSetInteger(0, OBJ_SL, OBJPROP_ZORDER,     5);
   ObjectSetString (0, OBJ_SL, OBJPROP_TEXT,       "SL");
   ObjectSetString (0, OBJ_SL, OBJPROP_TOOLTIP,    "Arraste para mover o Stop Loss");
   ObjectSetInteger(0, OBJ_SL, OBJPROP_TIMEFRAMES, g_linesVisible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);
}

//+------------------------------------------------------------------+
//| Cria o painel UI (Estilo Windows)                                |
//+------------------------------------------------------------------+
void CreatePanelUI()
{
   //--- Fundo do Painel
   if(ObjectFind(0, OBJ_PANEL_BG) < 0)
      ObjectCreate(0, OBJ_PANEL_BG, OBJ_RECTANGLE_LABEL, 0, 0, 0);

   ObjectSetInteger(0, OBJ_PANEL_BG, OBJPROP_XDISTANCE,   20);
   ObjectSetInteger(0, OBJ_PANEL_BG, OBJPROP_YDISTANCE,   30);
   ObjectSetInteger(0, OBJ_PANEL_BG, OBJPROP_XSIZE,       220);
   ObjectSetInteger(0, OBJ_PANEL_BG, OBJPROP_YSIZE,       120);
   ObjectSetInteger(0, OBJ_PANEL_BG, OBJPROP_BGCOLOR,     CLR_PANEL_BG);
   ObjectSetInteger(0, OBJ_PANEL_BG, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, OBJ_PANEL_BG, OBJPROP_COLOR,       CLR_PANEL_BRD);
   ObjectSetInteger(0, OBJ_PANEL_BG, OBJPROP_CORNER,      CORNER_LEFT_UPPER);
   ObjectSetInteger(0, OBJ_PANEL_BG, OBJPROP_SELECTABLE,  false);
   ObjectSetInteger(0, OBJ_PANEL_BG, OBJPROP_HIDDEN,      true);
   ObjectSetInteger(0, OBJ_PANEL_BG, OBJPROP_ZORDER,      10);

   //--- Label: Risk, USD:
   CreateLabel(OBJ_LBL_RISK, 35, 48, "Risk, USD:", CLR_TEXT, 10, "Arial", ANCHOR_LEFT_UPPER);

   //--- Edit: Risk, USD:
   if(ObjectFind(0, OBJ_EDIT_RISK) < 0)
      ObjectCreate(0, OBJ_EDIT_RISK, OBJ_EDIT, 0, 0, 0);
   SetupEdit(OBJ_EDIT_RISK, 115, 45, 105, 22, DoubleToString(g_riskUSD, 2), CLR_TEXT, false);

   //--- Label: Position size:
   CreateLabel(OBJ_LBL_LOT, 35, 80, "Position size:", CLR_TEXT, 10, "Arial", ANCHOR_LEFT_UPPER);

   //--- Edit: Position size: (Read-Only)
   if(ObjectFind(0, OBJ_EDIT_LOT) < 0)
      ObjectCreate(0, OBJ_EDIT_LOT, OBJ_EDIT, 0, 0, 0);
   SetupEdit(OBJ_EDIT_LOT, 115, 77, 105, 22, "0.00", CLR_LOT_TEXT, true);

   //--- Botão: Show lines / Hide lines
   if(ObjectFind(0, OBJ_BTN_TOGGLE) < 0)
      ObjectCreate(0, OBJ_BTN_TOGGLE, OBJ_BUTTON, 0, 0, 0);

   ObjectSetInteger(0, OBJ_BTN_TOGGLE, OBJPROP_XDISTANCE,  35);
   ObjectSetInteger(0, OBJ_BTN_TOGGLE, OBJPROP_YDISTANCE,  112);
   ObjectSetInteger(0, OBJ_BTN_TOGGLE, OBJPROP_XSIZE,      185);
   ObjectSetInteger(0, OBJ_BTN_TOGGLE, OBJPROP_YSIZE,      24);
   ObjectSetInteger(0, OBJ_BTN_TOGGLE, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
   ObjectSetInteger(0, OBJ_BTN_TOGGLE, OBJPROP_BGCOLOR,    C'225,225,225');
   ObjectSetInteger(0, OBJ_BTN_TOGGLE, OBJPROP_COLOR,      CLR_TEXT);
   ObjectSetInteger(0, OBJ_BTN_TOGGLE, OBJPROP_BORDER_COLOR, CLR_PANEL_BRD);
   ObjectSetInteger(0, OBJ_BTN_TOGGLE, OBJPROP_FONTSIZE,   10);
   ObjectSetString (0, OBJ_BTN_TOGGLE, OBJPROP_FONT,       "Arial");
   ObjectSetString (0, OBJ_BTN_TOGGLE, OBJPROP_TEXT,       g_linesVisible ? "Hide lines" : "Show lines");
   ObjectSetInteger(0, OBJ_BTN_TOGGLE, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, OBJ_BTN_TOGGLE, OBJPROP_HIDDEN,     true);
   ObjectSetInteger(0, OBJ_BTN_TOGGLE, OBJPROP_ZORDER,     20);
}

//+------------------------------------------------------------------+
//| Auxiliares de UI                                                 |
//+------------------------------------------------------------------+
void CreateLabel(string name, int x, int y, string text, color clr, int fontSize, string font, ENUM_ANCHOR_POINT anchor)
{
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);

   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,   x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,   y);
   ObjectSetInteger(0, name, OBJPROP_CORNER,      CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_COLOR,       clr);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,    fontSize);
   ObjectSetString (0, name, OBJPROP_FONT,        font);
   ObjectSetString (0, name, OBJPROP_TEXT,        text);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE,  false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,      true);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR,      anchor);
   ObjectSetInteger(0, name, OBJPROP_ZORDER,      20);
}

void SetupEdit(string name, int x, int y, int w, int h, string text, color txtClr, bool readOnly)
{
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,    x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,    y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE,        w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE,        h);
   ObjectSetInteger(0, name, OBJPROP_CORNER,       CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR,      CLR_INPUT_BG);
   ObjectSetInteger(0, name, OBJPROP_COLOR,        txtClr);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, CLR_PANEL_BRD);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,     11);
   ObjectSetString (0, name, OBJPROP_FONT,         "Arial");
   ObjectSetString (0, name, OBJPROP_TEXT,         text);
   ObjectSetInteger(0, name, OBJPROP_ALIGN,        ALIGN_RIGHT);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE,   false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,       true);
   ObjectSetInteger(0, name, OBJPROP_READONLY,     readOnly);
   ObjectSetInteger(0, name, OBJPROP_ZORDER,       20);
}

//+------------------------------------------------------------------+
//| Valor do tick por lote (na moeda da conta)                       |
//| Fórmula confiável: ContractSize * TickSize, com conversão        |
//+------------------------------------------------------------------+
double GetTickValuePerLot()
{
   double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double contract  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE);
   string profitCur = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT);
   string acctCur   = AccountInfoString(ACCOUNT_CURRENCY);

   if(tickSize <= 0.0 || contract <= 0.0) return 0.0;

   double tickValue = contract * tickSize;

   if(profitCur != acctCur)
   {
      string pair = profitCur + acctCur;
      if(SymbolSelect(pair, true))
      {
         double rate = SymbolInfoDouble(pair, SYMBOL_BID);
         if(rate > 0.0) tickValue *= rate;
      }
      else
      {
         pair = acctCur + profitCur;
         if(SymbolSelect(pair, true))
         {
            double rate = SymbolInfoDouble(pair, SYMBOL_ASK);
            if(rate > 0.0) tickValue /= rate;
         }
      }
   }
   return tickValue;
}

//+------------------------------------------------------------------+
//| Cálculo dos lotes (corrigido para indicador)                     |
//+------------------------------------------------------------------+
bool ComputeLots()
{
   g_lots    = 0.0;
   g_riskEst = 0.0;
   g_status  = "";
   g_entry   = 0.0;
   g_dir     = 0;

   double sl = ObjectGetDouble(0, OBJ_SL, OBJPROP_PRICE, 0);
   g_sl = sl;

   if(sl <= 0.0)         { g_status = "SL inválido";  return false; }
   if(g_riskUSD <= 0.0)  { g_status = "Risco <= 0";   return false; }

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   if(bid <= 0.0 || ask <= 0.0) { g_status = "Sem cotação"; return false; }

   double mid = (bid + ask) * 0.5;

   if(sl < mid)       { g_dir =  1; g_entry = ask; }
   else if(sl > mid)  { g_dir = -1; g_entry = bid; }
   else               { g_status = "SL = preço"; return false; }

   if((g_dir ==  1 && sl >= g_entry) ||
      (g_dir == -1 && sl <= g_entry))
   { g_status = "SL do lado errado"; return false; }

   ENUM_ORDER_TYPE ot = (g_dir == 1) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;

   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double step   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(step   <= 0.0) step   = 0.01;
   if(minLot <= 0.0) minLot = step;

   double lossPerLot = 0.0;
   double testVol    = minLot;

   // OrderCalcProfit SÓ funciona em EA/Script — indicador usa fallback
   if(MQLInfoInteger(MQL_PROGRAM_TYPE) == PROGRAM_SCRIPT ||
      MQLInfoInteger(MQL_PROGRAM_TYPE) == PROGRAM_EXPERT)
   {
      double profit = 0.0;
      if(OrderCalcProfit(ot, _Symbol, testVol, g_entry, sl, profit) &&
         MathAbs(profit) > 1e-10)
      {
         lossPerLot = MathAbs(profit) / testVol;
      }
   }

   // Fallback confiável para XAUUSD e metais em geral
   if(lossPerLot <= 1e-10)
   {
      double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
      double tickValue = GetTickValuePerLot();

      if(tickSize <= 0.0 || tickValue <= 0.0)
      {
         g_status = "Erro cálculo (tick)";
         return false;
      }

      lossPerLot = (MathAbs(g_entry - sl) / tickSize) * tickValue;
   }

   if(lossPerLot <= 1e-10) { g_status = "Perda/lote zero"; return false; }

   double rawLots = g_riskUSD / lossPerLot;
   double lots    = MathFloor(rawLots / step + 1e-9) * step;

   if(lots < minLot - 1e-9)
   {
      g_status = "Lote < mínimo (" + DoubleToString(minLot, 2) + ")";
      g_lots   = 0.0;
      return true;
   }
   if(lots > maxLot) lots = maxLot;

   g_riskEst = lots * lossPerLot;
   g_lots    = NormalizeDouble(lots, VolumeDigits(step));
   return true;
}

//+------------------------------------------------------------------+
//| Casas decimais do incremento                                     |
//+------------------------------------------------------------------+
int VolumeDigits(double step)
{
   if(step <= 0.0) return 2;
   string s = DoubleToString(step, 8);
   int dot  = StringFind(s, ".");
   if(dot < 0) return 0;
   int end = StringLen(s) - 1;
   while(end > dot && StringGetCharacter(s, end) == '0') end--;
   return end - dot;
}

//+------------------------------------------------------------------+
//| Atualiza todos os elementos                                      |
//+------------------------------------------------------------------+
void UpdateAll()
{
   ComputeLots();

   // Atualiza campo de Position Size
   string lotStr = (g_lots > 0.0) ? DoubleToString(g_lots, 2) : "0.00";
   ObjectSetString(0, OBJ_EDIT_LOT, OBJPROP_TEXT, lotStr);

   // Se houver erro (ex: lote mínimo), deixa a fonte cinza
   if(g_status != "" || g_lots <= 0.0)
      ObjectSetInteger(0, OBJ_EDIT_LOT, OBJPROP_COLOR, C'150,150,150');
   else
      ObjectSetInteger(0, OBJ_EDIT_LOT, OBJPROP_COLOR, CLR_LOT_TEXT);

   UpdatePipsPosition();
   ChartRedraw();
}

//+------------------------------------------------------------------+
//| Cria label dos pips                                              |
//+------------------------------------------------------------------+
void CreatePipsLabel()
{
   if(ObjectFind(0, OBJ_PIPS_LBL) >= 0) return;

   ObjectCreate(0, OBJ_PIPS_LBL, OBJ_LABEL, 0, 0, 0);
   ObjectSetInteger(0, OBJ_PIPS_LBL, OBJPROP_CORNER,     CORNER_RIGHT_UPPER);
   ObjectSetInteger(0, OBJ_PIPS_LBL, OBJPROP_COLOR,      CLR_PIPS_TEXT);
   ObjectSetInteger(0, OBJ_PIPS_LBL, OBJPROP_FONTSIZE,   8);
   ObjectSetString (0, OBJ_PIPS_LBL, OBJPROP_FONT,       "Arial");
   ObjectSetString (0, OBJ_PIPS_LBL, OBJPROP_TEXT,       "0 pts");
   ObjectSetInteger(0, OBJ_PIPS_LBL, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, OBJ_PIPS_LBL, OBJPROP_HIDDEN,     true);
   ObjectSetInteger(0, OBJ_PIPS_LBL, OBJPROP_BACK,       false);
   ObjectSetInteger(0, OBJ_PIPS_LBL, OBJPROP_ZORDER,     15);
   ObjectSetInteger(0, OBJ_PIPS_LBL, OBJPROP_ANCHOR,     ANCHOR_RIGHT_UPPER);
   ObjectSetInteger(0, OBJ_PIPS_LBL, OBJPROP_TIMEFRAMES, g_linesVisible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);
}

//+------------------------------------------------------------------+
//| Atualiza pips no canto direito                                   |
//+------------------------------------------------------------------+
void UpdatePipsPosition()
{
   if(ObjectFind(0, OBJ_PIPS_LBL) < 0 || !g_linesVisible) return;

   double slPrice = ObjectGetDouble(0, OBJ_SL, OBJPROP_PRICE, 0);
   if(slPrice <= 0.0) return;

   string pipStr = "0 pts";
   if(g_entry > 0.0)
   {
      double distPts = MathAbs(g_entry - slPrice) / _Point;
      pipStr = DoubleToString(distPts, 0) + " pts";
      if(g_dir ==  1) pipStr += "  \x25BC";  // ▼
      else if(g_dir == -1) pipStr += "  \x25B2"; // ▲
   }
   ObjectSetString(0, OBJ_PIPS_LBL, OBJPROP_TEXT, pipStr);

   int yPix = 0;
   int xDummy = 0;
   datetime tRef = iTime(_Symbol, _Period, 0);
   if(!ChartTimePriceToXY(0, 0, tRef, slPrice, xDummy, yPix))
      return;

   int rightMargin = 12;
   ObjectSetInteger(0, OBJ_PIPS_LBL, OBJPROP_CORNER,    CORNER_RIGHT_UPPER);
   ObjectSetInteger(0, OBJ_PIPS_LBL, OBJPROP_XDISTANCE, rightMargin);
   ObjectSetInteger(0, OBJ_PIPS_LBL, OBJPROP_YDISTANCE, yPix);
}
//+------------------------------------------------------------------+