using UniFix.Infrastructure.Persistence;
using Xunit;

namespace UniFix.UnitTests;

public class SqlScriptTests
{
    [Fact]
    public void Splits_statements_on_top_level_semicolons()
    {
        var statements = SqlScript.Split("select 1; select 2;\n");

        Assert.Equal(["select 1;", "select 2;"], statements);
    }

    [Fact]
    public void Keeps_a_trailing_statement_without_semicolon()
    {
        var statements = SqlScript.Split("select 1; create index ix on t (a)");

        Assert.Equal(["select 1;", "create index ix on t (a)"], statements);
    }

    [Fact]
    public void Ignores_comment_only_chunks()
    {
        var statements = SqlScript.Split("-- header\n-- more header\nselect 1;\n-- trailing note\n");

        Assert.Equal(["-- header\n-- more header\nselect 1;"], statements);
    }

    [Fact]
    public void Semicolons_inside_strings_and_comments_do_not_split()
    {
        const string sql = """
            insert into t values ('a;b', 'it''s; fine');
            -- a comment with ; inside
            /* block ; comment */
            select 'done';
            """;

        var statements = SqlScript.Split(sql);

        Assert.Equal(2, statements.Count);
        Assert.StartsWith("insert into t values", statements[0]);
        Assert.StartsWith("-- a comment", statements[1]);
    }

    [Fact]
    public void Escaped_strings_honour_backslash_escapes()
    {
        var statements = SqlScript.Split(@"select E'it\'s; not a split'; select 2;");

        Assert.Equal([@"select E'it\'s; not a split';", "select 2;"], statements);
    }

    [Fact]
    public void Nested_block_comments_are_skipped()
    {
        var statements = SqlScript.Split("/* outer /* inner ; */ still ; */ select 1;");

        Assert.Equal(["/* outer /* inner ; */ still ; */ select 1;"], statements);
    }

    [Fact]
    public void Dollar_quoted_bodies_are_one_statement()
    {
        const string sql = """
            do $$
            begin
              insert into roles values (5, 'Teacher', 'x');
            end $$;
            select 1;
            """;

        var statements = SqlScript.Split(sql);

        Assert.Equal(2, statements.Count);
        Assert.StartsWith("do $$", statements[0]);
        Assert.EndsWith("end $$;", statements[0]);
    }

    [Fact]
    public void Tagged_dollar_quotes_and_parameters_are_distinguished()
    {
        var statements = SqlScript.Split(
            "create function f() returns int language sql as $body$ select $1; $body$; select $1;");

        Assert.Equal(
            ["create function f() returns int language sql as $body$ select $1; $body$;", "select $1;"],
            statements);
    }

    [Fact]
    public void Migration_011_splits_so_enum_values_commit_before_use()
    {
        var path = FindMigration("011_member_roles_and_user_delete.sql");
        var statements = SqlScript.Split(File.ReadAllText(path));

        // alter type add value must be its own statement, before the roles insert.
        var alterIndex = statements.ToList().FindIndex(s => s.StartsWith("alter type user_role"));
        var insertIndex = statements.ToList().FindIndex(s => s.StartsWith("insert into roles"));
        Assert.True(alterIndex >= 0, "expected an alter type statement");
        Assert.True(insertIndex > alterIndex, "roles insert must run after the enum change commits");
        Assert.All(statements, s => Assert.False(
            s.StartsWith("alter type") && s.Contains("insert into"),
            "alter type and its use must never share one batch"));
    }

    [Fact]
    public void Every_repo_script_splits_into_balanced_dollar_quotes()
    {
        foreach (var path in RepoScripts())
        {
            var statements = SqlScript.Split(File.ReadAllText(path));
            Assert.NotEmpty(statements);
            foreach (var statement in statements)
            {
                var dollars = statement.Split("$$").Length - 1;
                Assert.True(dollars % 2 == 0, $"{Path.GetFileName(path)}: unbalanced $$ in statement: {statement[..Math.Min(80, statement.Length)]}");
            }
        }
    }

    private static string FindMigration(string name)
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (dir is not null)
        {
            var candidate = Path.Combine(dir.FullName, "db", "migrations", name);
            if (File.Exists(candidate)) return candidate;
            dir = dir.Parent;
        }

        throw new FileNotFoundException($"Could not locate db/migrations/{name}");
    }

    private static IEnumerable<string> RepoScripts()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (dir is not null)
        {
            var dbDir = Path.Combine(dir.FullName, "db");
            if (Directory.Exists(dbDir))
            {
                return Directory.GetFiles(dbDir, "*.sql", SearchOption.AllDirectories)
                    .OrderBy(x => x, StringComparer.Ordinal)
                    .ToArray();
            }

            dir = dir.Parent;
        }

        throw new DirectoryNotFoundException("Could not locate the db/ scripts folder");
    }
}
