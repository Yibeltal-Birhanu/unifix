using UniFix.Application.Common;
using UniFix.Application.Reports;
using UniFix.Domain;

namespace UniFix.UnitTests;

public sealed class TechnicianTaskOrderTests
{
    private static readonly DateTime Now = DateTime.UtcNow;
    private static readonly Guid FirstId = Guid.Parse("00000000-0000-0000-0000-000000000001");
    private static readonly Guid SecondId = Guid.Parse("00000000-0000-0000-0000-000000000002");

    [Fact]
    public void Overdue_tasks_sort_before_future_deadlines()
    {
        var overdue = Key(Now.AddHours(-1), FirstId);
        var future = Key(Now.AddHours(1), SecondId);

        Assert.True(TechnicianTaskOrder.Compare(overdue, future) < 0);
    }

    [Fact]
    public void Earlier_deadlines_sort_before_later_ones_and_no_deadline_sorts_last()
    {
        var earlier = Key(Now.AddHours(1), FirstId);
        var later = Key(Now.AddHours(2), SecondId);
        var noDeadline = TechnicianTaskOrder.Key(
            null, ReportStatus.InProgress, PriorityLevel.Normal, SecondId, Now);

        Assert.True(TechnicianTaskOrder.Compare(earlier, later) < 0);
        Assert.True(TechnicianTaskOrder.Compare(later, noDeadline) < 0);
    }

    [Fact]
    public void Higher_priority_wins_when_deadlines_match()
    {
        var high = TechnicianTaskOrder.Key(
            Now.AddHours(1), ReportStatus.InProgress, PriorityLevel.High, SecondId, Now);
        var normal = TechnicianTaskOrder.Key(
            Now.AddHours(1), ReportStatus.InProgress, PriorityLevel.Normal, FirstId, Now);

        Assert.True(TechnicianTaskOrder.Compare(high, normal) < 0);
    }

    [Fact]
    public void Id_breaks_otherwise_equal_ties_stably()
    {
        var first = Key(Now.AddHours(1), FirstId);
        var second = Key(Now.AddHours(1), SecondId);

        Assert.True(TechnicianTaskOrder.Compare(first, second) < 0);
    }

    [Fact]
    public void Cursor_round_trips_and_advances_the_list()
    {
        var cursorKey = Key(Now.AddHours(1), FirstId);
        var encoded = TechnicianTaskOrder.Encode(cursorKey);

        Assert.Equal(cursorKey, TechnicianTaskOrder.Decode(encoded));
        Assert.True(TechnicianTaskOrder.Compare(Key(Now.AddHours(2), SecondId), cursorKey) > 0);
        Assert.Null(TechnicianTaskOrder.Decode("!!!"));
        Assert.Null(TechnicianTaskOrder.Decode(Hashing.Base64Url(
            System.Text.Encoding.UTF8.GetBytes("0|9999999999999999999|-1|" + FirstId.ToString("N")))));
    }

    private static TechnicianSortKey Key(DateTime dueAt, Guid id) =>
        TechnicianTaskOrder.Key(dueAt, ReportStatus.InProgress, PriorityLevel.Normal, id, Now);
}
