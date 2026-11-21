function orderWriteAccess({ issuer, jwksUrl } = {}) {
  if (!issuer && !jwksUrl) return (_request, _response, next) => next();
  if (!issuer || !jwksUrl) throw new Error("Both OIDC_ISSUER and OIDC_JWKS_URL are required");
  const verifier = import("jose").then(({ createRemoteJWKSet, jwtVerify }) => {
    const keys = createRemoteJWKSet(new URL(jwksUrl), { timeoutDuration: 2000 });
    return (token) => jwtVerify(token, keys, {
      issuer, audience: "orders-api", algorithms: ["RS256"], requiredClaims: ["exp", "sub"]
    });
  });
  return async (request, response, next) => {
    const token = /^Bearer (\S+)$/i.exec(request.get("authorization") || "")?.[1];
    try {
      if (!token) throw new Error("Bearer token missing");
      const { payload } = await (await verifier)(token);
      if (!Array.isArray(payload.realm_access?.roles) || !payload.realm_access.roles.includes("order-writer")) {
        return response.status(403).json({ message: "Sipariş oluşturma yetkisi gerekli." });
      }
    } catch {
      return response.status(401).set("WWW-Authenticate", "Bearer").json({ message: "Geçerli bir oturum gerekli." });
    }
    next();
  };
}

module.exports = { orderWriteAccess };
