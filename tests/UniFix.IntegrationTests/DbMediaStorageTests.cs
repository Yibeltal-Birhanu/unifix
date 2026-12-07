using System.Security.Cryptography;
using Npgsql;
using UniFix.Infrastructure.Storage;
using Xunit;

namespace UniFix.IntegrationTests;

public sealed class DbMediaStorageTests
{
    private static string ConnectionString =>
        Environment.GetEnvironmentVariable("UNIFIX_TEST_CONNECTION")
        ?? "Host=localhost;Port=55432;Database=unifix;Username=postgres;Password=postgres";

    [Fact]
    public async Task Uploaded_image_bytes_are_stored_and_read_back_from_postgres()
    {
        var payload = new byte[]
        {
            0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
            1, 2, 3, 4, 5, 6, 7, 8, 9, 10,
        };
        var keyPrefix = "test-media-" + Guid.NewGuid().ToString("N");
        string? storageKey = null;

        await using var dataSource = NpgsqlDataSource.Create(ConnectionString);

        try
        {
            var firstInstance = new DbMediaStorage(dataSource);
            var stored = await firstInstance.SaveAsync(
                new MemoryStream(payload),
                "image/png",
                keyPrefix,
                CancellationToken.None);
            storageKey = stored.StorageKey;

            Assert.StartsWith(keyPrefix + "/", stored.StorageKey);
            Assert.EndsWith(".png", stored.StorageKey);
            Assert.Equal("image/png", stored.ContentType);
            Assert.Equal(payload.Length, stored.ByteSize);
            Assert.Equal(SHA256.HashData(payload), stored.Sha256);

            var secondInstance = new DbMediaStorage(dataSource);
            var opened = await secondInstance.OpenAsync(stored.StorageKey, CancellationToken.None);

            Assert.NotNull(opened);
            Assert.Equal("image/png", opened.Value.ContentType);
            await using var content = opened.Value.Content;
            await using var output = new MemoryStream();
            await content.CopyToAsync(output, CancellationToken.None);
            Assert.Equal(payload, output.ToArray());

            Assert.Null(await secondInstance.OpenAsync(
                "does-not-exist/" + Guid.NewGuid().ToString("N"),
                CancellationToken.None));
        }
        finally
        {
            if (storageKey != null)
            {
                await using var connection = await dataSource.OpenConnectionAsync();
                await using var command = new NpgsqlCommand(
                    "delete from media_content where storage_key = @storageKey",
                    connection);
                command.Parameters.AddWithValue("storageKey", storageKey);
                await command.ExecuteNonQueryAsync();
            }
        }
    }
}
