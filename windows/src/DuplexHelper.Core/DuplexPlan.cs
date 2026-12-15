namespace DuplexHelper.Core;

/// <summary>What goes on one side of a sheet: a page (numbered from 1) or a blank page.</summary>
public readonly record struct SideSlot(int Page)
{
    public static SideSlot Blank => new(0);
    public static SideSlot Of(int page) => new(page);
    public bool IsBlank => Page == 0;
    public override string ToString() => IsBlank ? "blank" : Page.ToString();
}

/// <summary>One sheet of paper: a front page and a back (a page, a blank page, or nothing).</summary>
public sealed record SheetLayout(int Number, int Front, SideSlot? Back);

/// <summary>
/// Works out which pages go in each of the two print runs.
/// Side 1 prints the odd pages in order. Side 2 prints the even pages,
/// plus a blank page for the last sheet of an odd-length document if asked, optionally reversed.
/// </summary>
public sealed record DuplexPlan
{
    public DuplexPlan(int pageCount, bool addBlankBack = true, bool reverseSide2 = false)
    {
        PageCount = Math.Max(0, pageCount);
        AddBlankBack = addBlankBack;
        ReverseSide2 = reverseSide2;
    }

    public int PageCount { get; }
    public bool AddBlankBack { get; }
    public bool ReverseSide2 { get; }

    public int SheetCount => (PageCount + 1) / 2;
    public bool HasOddPageCount => PageCount % 2 == 1;

    /// <summary>A one-page (or empty) document has nothing to print on side 2.</summary>
    public bool NeedsSecondSide => PageCount >= 2;

    public bool AddsBlankPage => NeedsSecondSide && HasOddPageCount && AddBlankBack;

    public bool RemoveLastSheetBeforeSide2 => NeedsSecondSide && HasOddPageCount && !AddBlankBack;

    /// <summary>Pages for side 1: 1, 3, 5 …</summary>
    public IReadOnlyList<int> Side1 =>
        Enumerable.Range(0, SheetCount).Select(i => i * 2 + 1).ToList();

    /// <summary>Slots for side 2: 2, 4, 6 … (+ blank), reversed if asked.</summary>
    public IReadOnlyList<SideSlot> Side2
    {
        get
        {
            if (!NeedsSecondSide) return [];
            var slots = Enumerable.Range(1, PageCount / 2).Select(i => SideSlot.Of(i * 2)).ToList();
            if (AddsBlankPage) slots.Add(SideSlot.Blank);
            if (ReverseSide2) slots.Reverse();
            return slots;
        }
    }

    public IReadOnlyList<SheetLayout> Sheets =>
        Enumerable.Range(0, SheetCount).Select(i =>
        {
            int front = i * 2 + 1;
            int backPage = front + 1;
            SideSlot? back = backPage <= PageCount ? SideSlot.Of(backPage)
                : AddsBlankPage ? SideSlot.Blank
                : null;
            return new SheetLayout(i + 1, front, back);
        }).ToList();

    /// <summary>A short list like "1, 3, 5" or "1, 3, 5 … 21".</summary>
    public static string Describe(IReadOnlyList<int> pages)
    {
        if (pages.Count == 0) return "none";
        if (pages.Count <= 5) return string.Join(", ", pages);
        return $"{string.Join(", ", pages.Take(3))} … {pages[^1]}";
    }
}
