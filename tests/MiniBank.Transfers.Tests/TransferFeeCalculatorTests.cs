using MiniBank.Transfers.Domain;
using Xunit;

namespace MiniBank.Transfers.Tests;

public class TransferFeeCalculatorTests
{
    [Theory]
    [InlineData(425.00, 2.13)]
    [InlineData(601.00, 3.01)]
    [InlineData(1000.00, 5.00)]
    [InlineData(100.00, 2.00)]
    public void Cross_currency_fee_rounds_half_cents_up(decimal amount, decimal expected) =>
        Assert.Equal(expected, TransferFeeCalculator.Compute(amount, crossCurrency: true));

    [Fact]
    public void Same_currency_fee_is_fixed() =>
        Assert.Equal(0.50m, TransferFeeCalculator.Compute(1234.56m, crossCurrency: false));
}