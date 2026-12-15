using DuplexHelper.Core;

namespace DuplexHelper.Core.Tests;

[TestClass]
public sealed class DuplexPlanTests
{
    private static SideSlot P(int n) => SideSlot.Of(n);
    private static readonly SideSlot Blank = SideSlot.Blank;

    // Even page counts

    [TestMethod]
    public void EvenPageCountPrintsOddsThenEvens()
    {
        var plan = new DuplexPlan(6);
        CollectionAssert.AreEqual(new[] { 1, 3, 5 }, plan.Side1.ToArray());
        CollectionAssert.AreEqual(new[] { P(2), P(4), P(6) }, plan.Side2.ToArray());
        Assert.AreEqual(3, plan.SheetCount);
        Assert.IsFalse(plan.AddsBlankPage);
        Assert.IsFalse(plan.RemoveLastSheetBeforeSide2);
    }

    [TestMethod]
    public void EvenPageCountNeverAddsBlank()
    {
        var plan = new DuplexPlan(4, addBlankBack: true);
        Assert.IsFalse(plan.Side2.Contains(Blank));
        Assert.AreEqual(plan.Side1.Count, plan.Side2.Count);
    }

    [TestMethod]
    public void TwoPages()
    {
        var plan = new DuplexPlan(2);
        CollectionAssert.AreEqual(new[] { 1 }, plan.Side1.ToArray());
        CollectionAssert.AreEqual(new[] { P(2) }, plan.Side2.ToArray());
        Assert.AreEqual(1, plan.SheetCount);
    }

    // Odd page counts

    [TestMethod]
    public void OddPageCountAddsBlankBackByDefault()
    {
        var plan = new DuplexPlan(5);
        CollectionAssert.AreEqual(new[] { 1, 3, 5 }, plan.Side1.ToArray());
        CollectionAssert.AreEqual(new[] { P(2), P(4), Blank }, plan.Side2.ToArray());
        Assert.IsTrue(plan.AddsBlankPage);
        Assert.IsFalse(plan.RemoveLastSheetBeforeSide2);
        Assert.AreEqual(plan.Side1.Count, plan.Side2.Count, "Every sheet should go through twice");
    }

    [TestMethod]
    public void OddPageCountWithoutBlankBack()
    {
        var plan = new DuplexPlan(5, addBlankBack: false);
        CollectionAssert.AreEqual(new[] { 1, 3, 5 }, plan.Side1.ToArray());
        CollectionAssert.AreEqual(new[] { P(2), P(4) }, plan.Side2.ToArray());
        Assert.IsFalse(plan.AddsBlankPage);
        Assert.IsTrue(plan.RemoveLastSheetBeforeSide2);
    }

    [TestMethod]
    public void ThreePages()
    {
        var plan = new DuplexPlan(3);
        CollectionAssert.AreEqual(new[] { 1, 3 }, plan.Side1.ToArray());
        CollectionAssert.AreEqual(new[] { P(2), Blank }, plan.Side2.ToArray());
    }

    // Reverse

    [TestMethod]
    public void ReverseEvenPageCount()
    {
        var plan = new DuplexPlan(6, reverseSide2: true);
        CollectionAssert.AreEqual(new[] { 1, 3, 5 }, plan.Side1.ToArray(), "Side 1 is never reversed");
        CollectionAssert.AreEqual(new[] { P(6), P(4), P(2) }, plan.Side2.ToArray());
    }

    [TestMethod]
    public void ReverseOddPageCountPutsBlankFirst()
    {
        var plan = new DuplexPlan(5, addBlankBack: true, reverseSide2: true);
        CollectionAssert.AreEqual(new[] { Blank, P(4), P(2) }, plan.Side2.ToArray());
    }

    [TestMethod]
    public void ReverseOddPageCountWithoutBlank()
    {
        var plan = new DuplexPlan(7, addBlankBack: false, reverseSide2: true);
        CollectionAssert.AreEqual(new[] { 1, 3, 5, 7 }, plan.Side1.ToArray());
        CollectionAssert.AreEqual(new[] { P(6), P(4), P(2) }, plan.Side2.ToArray());
        Assert.IsTrue(plan.RemoveLastSheetBeforeSide2);
    }

    // Single page and empty

    [TestMethod]
    public void SinglePageHasNoSecondSide()
    {
        foreach (var blank in new[] { true, false })
        foreach (var reverse in new[] { true, false })
        {
            var plan = new DuplexPlan(1, blank, reverse);
            CollectionAssert.AreEqual(new[] { 1 }, plan.Side1.ToArray());
            Assert.AreEqual(0, plan.Side2.Count);
            Assert.IsFalse(plan.NeedsSecondSide);
            Assert.IsFalse(plan.AddsBlankPage);
            Assert.IsFalse(plan.RemoveLastSheetBeforeSide2);
            CollectionAssert.AreEqual(new[] { new SheetLayout(1, 1, null) }, plan.Sheets.ToArray());
        }
    }

    [TestMethod]
    public void EmptyDocument()
    {
        var plan = new DuplexPlan(0);
        Assert.AreEqual(0, plan.Side1.Count);
        Assert.AreEqual(0, plan.Side2.Count);
        Assert.AreEqual(0, plan.SheetCount);
        Assert.AreEqual(0, plan.Sheets.Count);
    }

    // Sheet map

    [TestMethod]
    public void SheetsWithBlankBack()
    {
        var plan = new DuplexPlan(5, addBlankBack: true);
        CollectionAssert.AreEqual(new[]
        {
            new SheetLayout(1, 1, P(2)),
            new SheetLayout(2, 3, P(4)),
            new SheetLayout(3, 5, Blank),
        }, plan.Sheets.ToArray());
    }

    [TestMethod]
    public void SheetsWithoutBlankBack()
    {
        var plan = new DuplexPlan(5, addBlankBack: false);
        Assert.AreEqual(new SheetLayout(3, 5, null), plan.Sheets[^1]);
    }

    // Properties over many sizes

    [TestMethod]
    public void EveryPageIsPrintedExactlyOnce()
    {
        for (int count = 1; count <= 41; count++)
        foreach (var blank in new[] { true, false })
        foreach (var reverse in new[] { true, false })
        {
            var plan = new DuplexPlan(count, blank, reverse);
            var side2Pages = plan.Side2.Where(s => !s.IsBlank).Select(s => s.Page).ToList();
            var all = plan.Side1.Concat(side2Pages).OrderBy(n => n).ToArray();
            CollectionAssert.AreEqual(Enumerable.Range(1, count).ToArray(), all, $"pages {count}, blank {blank}, reverse {reverse}");
            Assert.IsTrue(plan.Side1.All(n => n % 2 == 1));
            Assert.IsTrue(side2Pages.All(n => n % 2 == 0));
            Assert.AreEqual(count > 1 && count % 2 == 1 && blank ? 1 : 0, plan.Side2.Count(s => s.IsBlank));
        }
    }

    [TestMethod]
    public void EachBackLinesUpWithItsFront()
    {
        for (int count = 2; count <= 30; count++)
        {
            var plan = new DuplexPlan(count, addBlankBack: true);
            Assert.AreEqual(plan.Side1.Count, plan.Side2.Count);
            foreach (var (front, back) in plan.Side1.Zip(plan.Side2))
            {
                if (back.IsBlank) Assert.AreEqual(count, front, "Only the last sheet gets a blank back");
                else Assert.AreEqual(front + 1, back.Page);
            }
            var reversed = new DuplexPlan(count, addBlankBack: true, reverseSide2: true);
            CollectionAssert.AreEqual(plan.Side2.Reverse().ToArray(), reversed.Side2.ToArray());
        }
    }

    [TestMethod]
    public void Describe()
    {
        Assert.AreEqual("1, 3, 5", DuplexPlan.Describe([1, 3, 5]));
        Assert.AreEqual("1, 3, 5 … 13", DuplexPlan.Describe([1, 3, 5, 7, 9, 11, 13]));
        Assert.AreEqual("none", DuplexPlan.Describe([]));
    }
}
