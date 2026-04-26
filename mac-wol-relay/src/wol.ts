import { createSocket } from "node:dgram";

const MAC_RE = /^([0-9a-f]{2})[:\-]?([0-9a-f]{2})[:\-]?([0-9a-f]{2})[:\-]?([0-9a-f]{2})[:\-]?([0-9a-f]{2})[:\-]?([0-9a-f]{2})$/i;

/**
 * Parse and validate a MAC address in colon, hyphen, or plain-hex form.
 * Returns the 6-byte Buffer, or null if invalid.
 */
function parseMac(macAddress: string): Buffer | null {
  // Normalise: strip colons/hyphens then check length
  const stripped = macAddress.replace(/[:\-]/g, "");
  if (!/^[0-9a-f]{12}$/i.test(stripped)) return null;

  const match = MAC_RE.exec(macAddress.replace(/[:\-]/g, "").replace(/(.{2})/g, "$1:").slice(0, -1));
  if (!match) return null;

  const bytes = Buffer.alloc(6);
  for (let i = 0; i < 6; i++) {
    bytes[i] = parseInt(match[i + 1]!, 16);
  }
  return bytes;
}

/** Build the 102-byte WoL magic packet. */
function buildMagicPacket(macBytes: Buffer): Buffer {
  const packet = Buffer.alloc(102);
  // 6 bytes of 0xFF
  packet.fill(0xff, 0, 6);
  // MAC repeated 16 times
  for (let i = 0; i < 16; i++) {
    macBytes.copy(packet, 6 + i * 6);
  }
  return packet;
}

/**
 * Send a WoL magic packet for the given MAC address to each broadcast address.
 * Resolves after all sends complete.
 */
export async function sendMagicPacket(
  macAddress: string,
  broadcasts: string[],
  port: number
): Promise<void> {
  const macBytes = parseMac(macAddress);
  if (!macBytes) {
    throw new Error(`Invalid MAC address: ${macAddress}`);
  }

  const packet = buildMagicPacket(macBytes);

  await new Promise<void>((resolve, reject) => {
    const socket = createSocket("udp4");

    socket.once("error", (err) => {
      socket.close();
      reject(err);
    });

    socket.bind(() => {
      socket.setBroadcast(true);

      const sends = broadcasts.map(
        (address) =>
          new Promise<void>((res, rej) => {
            socket.send(packet, 0, packet.length, port, address, (err) => {
              if (err) rej(err);
              else res();
            });
          })
      );

      Promise.all(sends)
        .then(() => {
          socket.close();
          resolve();
        })
        .catch((err: unknown) => {
          socket.close();
          reject(err);
        });
    });
  });
}

/**
 * Normalise a MAC address to colon-separated uppercase form.
 * Returns null if invalid.
 */
export function normalizeMac(macAddress: string): string | null {
  const stripped = macAddress.replace(/[:\-]/g, "");
  if (!/^[0-9a-f]{12}$/i.test(stripped)) return null;
  return stripped.match(/.{2}/g)!.join(":").toUpperCase();
}
