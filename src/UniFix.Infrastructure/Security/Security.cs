using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using Microsoft.IdentityModel.Tokens;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Domain;

namespace UniFix.Infrastructure.Security;

public sealed class JwtOptions
{
    public string Issuer { get; init; } = "unifix";
    public string Audience { get; init; } = "unifix-clients";
    public string Key { get; init; } = string.Empty;
    public int AccessMinutes { get; init; } = 15;
    public int RefreshDays { get; init; } = 30;
}

public sealed class JwtTokenService : ITokenService
{
    private readonly JwtOptions _options;

    public JwtTokenService(JwtOptions options) => _options = options;

    public int AccessTokenSeconds => _options.AccessMinutes * 60;
    public int RefreshTokenDays => _options.RefreshDays;

    public string CreateAccessToken(User user, IReadOnlyCollection<RoleName> roles, DateTime now)
    {
        var claims = new List<Claim>
        {
            new("sub", user.Id.ToString()),
            new("name", user.FullName),
            new("email", user.Email)
        };

        if (user.UniversityId is { } universityId)
            claims.Add(new Claim("uni", universityId.ToString()));

        foreach (var role in roles)
            claims.Add(new Claim("role", role.ToString()));

        var descriptor = new SecurityTokenDescriptor
        {
            Issuer = _options.Issuer,
            Audience = _options.Audience,
            IssuedAt = now,
            NotBefore = now,
            Expires = now.AddSeconds(AccessTokenSeconds),
            Subject = new ClaimsIdentity(claims),
            SigningCredentials = new SigningCredentials(
                new SymmetricSecurityKey(Encoding.UTF8.GetBytes(_options.Key)),
                SecurityAlgorithms.HmacSha256)
        };

        var handler = new JwtSecurityTokenHandler();
        return handler.WriteToken(handler.CreateToken(descriptor));
    }

    public (string Token, byte[] Hash) CreateRefreshToken()
    {
        var token = Hashing.Base64Url(RandomNumberGenerator.GetBytes(32));
        return (token, Hashing.Sha256(token));
    }

    public byte[] HashRefreshToken(string token) => Hashing.Sha256(token);
}

public sealed class BcryptPasswordHasher : IPasswordHasher
{
    public bool Verify(string password, string hash)
    {
        if (string.IsNullOrEmpty(password) || string.IsNullOrEmpty(hash) || hash == "!") return false;
        try
        {
            return BCrypt.Net.BCrypt.Verify(password, hash);
        }
        catch (BCrypt.Net.SaltParseException)
        {
            return false;
        }
    }

    public string Hash(string password) => BCrypt.Net.BCrypt.HashPassword(password, workFactor: 11);
}
