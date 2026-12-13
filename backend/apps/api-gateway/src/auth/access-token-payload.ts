/**
 * Shape of the access token issued by the identity service. The gateway
 * only verifies these tokens; it never issues or refreshes them.
 */
export interface AccessTokenPayload {
  /** Subject: the user id owned by the identity service. */
  sub: string;
  role?: string;
  email?: string;
  isGuest?: boolean;
  /** Standard JWT claims are validated by jsonwebtoken. */
  iat?: number;
  exp?: number;
  iss?: string;
  aud?: string | string[];
  [claim: string]: unknown;
}

export interface AuthenticatedUser {
  id: string;
  role: string;
  email?: string;
  isGuest: boolean;
}
