namespace UniFix.Infrastructure.Persistence;

/// <summary>
/// Splits a PostgreSQL script into individual statements.
///
/// Npgsql sends a multi-statement command as one simple-query batch, which
/// PostgreSQL wraps in an implicit transaction. A migration like
/// 011_member_roles_and_user_delete.sql adds enum values and then uses them,
/// and PostgreSQL refuses that in one transaction (55P04, "unsafe use of new
/// value"). Executing each statement as its own command reproduces the
/// autocommit semantics of <c>psql -f</c>; scripts that opt into a transaction
/// with their own BEGIN/COMMIT still get exactly one.
///
/// The splitter understands the constructs the repo's scripts use: line
/// comments, nested block comments, single-quoted strings ('' escapes, plus
/// backslash escapes in E'...'), and dollar-quoted blocks ($tag$ ... $tag$).
/// </summary>
public static class SqlScript
{
    public static IReadOnlyList<string> Split(string? sql)
    {
        var statements = new List<string>();
        if (string.IsNullOrWhiteSpace(sql)) return statements;

        var start = 0;          // first char of the statement being scanned
        var hasContent = false; // saw SQL, not just whitespace/comments
        var i = 0;
        while (i < sql.Length)
        {
            var c = sql[i];

            if (c == '-' && Next(sql, i) == '-')
            {
                i += 2;
                while (i < sql.Length && sql[i] != '\n') i++;
                continue;
            }

            if (c == '/' && Next(sql, i) == '*')
            {
                i = SkipBlockComment(sql, i);
                continue;
            }

            if (c == '\'')
            {
                hasContent = true;
                i = SkipQuoted(sql, i, backslashEscapes: false);
                continue;
            }

            if ((c == 'E' || c == 'e')
                && Next(sql, i) == '\''
                && (i == 0 || !IsIdentifierChar(sql[i - 1])))
            {
                hasContent = true;
                i = SkipQuoted(sql, i + 1, backslashEscapes: true);
                continue;
            }

            if (c == '$')
            {
                var delimiter = ReadDollarTag(sql, i);
                if (delimiter is not null)
                {
                    hasContent = true;
                    i = SkipDollarQuoted(sql, i, delimiter);
                    continue;
                }
            }

            if (c == ';')
            {
                if (hasContent) statements.Add(sql[start..(i + 1)].Trim());
                hasContent = false;
                start = i + 1;
                i++;
                continue;
            }

            if (!char.IsWhiteSpace(c)) hasContent = true;
            i++;
        }

        if (hasContent) statements.Add(sql[start..].Trim());
        return statements;
    }

    private static char Next(string sql, int i) => i + 1 < sql.Length ? sql[i + 1] : '\0';

    private static bool IsIdentifierChar(char c) => char.IsLetterOrDigit(c) || c == '_' || c == '$';

    /// <summary>i points at the opening quote; returns the index after the closing quote.</summary>
    private static int SkipQuoted(string sql, int i, bool backslashEscapes)
    {
        i++;
        while (i < sql.Length)
        {
            if (backslashEscapes && sql[i] == '\\')
            {
                i += 2;
                continue;
            }

            if (sql[i] == '\'')
            {
                // '' is an escaped quote; a lone quote closes the string.
                if (Next(sql, i) == '\'') { i += 2; continue; }
                return i + 1;
            }

            i++;
        }

        return sql.Length; // unterminated: let the server report it
    }

    /// <summary>i points at "/*"; returns the index after the matching "*/". Postgres allows nesting.</summary>
    private static int SkipBlockComment(string sql, int i)
    {
        var depth = 0;
        while (i < sql.Length)
        {
            if (sql[i] == '/' && Next(sql, i) == '*') { depth++; i += 2; continue; }
            if (sql[i] == '*' && Next(sql, i) == '/')
            {
                depth--;
                i += 2;
                if (depth == 0) return i;
                continue;
            }

            i++;
        }

        return sql.Length;
    }

    /// <summary>
    /// i points at '$'. Returns the full delimiter ("$$" or "$tag$") when this is
    /// the start of a dollar-quoted string, or null for things like $1 parameters.
    /// </summary>
    private static string? ReadDollarTag(string sql, int i)
    {
        var j = i + 1;
        while (j < sql.Length && (char.IsLetterOrDigit(sql[j]) || sql[j] == '_')) j++;
        if (j >= sql.Length || sql[j] != '$') return null;

        var tag = sql[(i + 1)..j];
        if (tag.Length > 0 && char.IsDigit(tag[0])) return null; // $1, $2, ...
        return sql[i..(j + 1)];
    }

    private static int SkipDollarQuoted(string sql, int i, string delimiter)
    {
        var end = sql.IndexOf(delimiter, i + delimiter.Length, StringComparison.Ordinal);
        return end < 0 ? sql.Length : end + delimiter.Length;
    }
}
