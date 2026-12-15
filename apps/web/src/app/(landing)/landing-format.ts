/** Paise → the reference's en-IN rupee label, shared by server and client. */
export function rupees(paise: number) {
  return `₹${(paise / 100).toLocaleString("en-IN", { maximumFractionDigits: 2 })}`;
}
