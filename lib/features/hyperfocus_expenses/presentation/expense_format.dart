import 'package:intl/intl.dart';

/// Moeda do idioma ativo (pt → R$).
NumberFormat expenseCurrency(String localeName) =>
    NumberFormat.simpleCurrency(locale: localeName);

/// Casas decimais da moeda do idioma (0 no iene).
int expenseDecimalDigits(String localeName) =>
    expenseCurrency(localeName).maximumFractionDigits;

/// Valor no formato do idioma, sem o símbolo, para o campo de edição.
String expenseAmountInput(double amount, String localeName) =>
    NumberFormat.decimalPatternDigits(
      locale: localeName,
      decimalDigits: expenseDecimalDigits(localeName),
    ).format(amount);

/// Mês por extenso; com o ano quando não é o de [today].
String expenseMonthName(DateTime month, DateTime today, String localeName) =>
    (month.year == today.year
            ? DateFormat.MMMM(localeName)
            : DateFormat.yMMMM(localeName))
        .format(month);
