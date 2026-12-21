package com.aartiq.aavija

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities

/**
 * Coarse connectivity facts used only for analytics parameters.
 *
 * Aavija never requires internet for local Wi-Fi transfers. "Internet available"
 * means Android reports a validated, internet-capable network; "local Wi-Fi
 * available" only means a Wi-Fi transport exists. SSIDs, BSSIDs, MAC addresses
 * and peer identities are never read.
 */
object AavijaConnectivity {

    data class Snapshot(
        val internetAvailable: Boolean,
        val localWifiAvailable: Boolean,
    )

    fun snapshot(context: Context): Snapshot = Snapshot(
        internetAvailable = hasCapability(context, NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
            hasCapability(context, NetworkCapabilities.NET_CAPABILITY_VALIDATED),
        localWifiAvailable = hasTransport(context, NetworkCapabilities.TRANSPORT_WIFI),
    )

    fun internetAvailable(context: Context): Boolean = snapshot(context).internetAvailable

    /**
     * Observe internet availability changes for the lifetime of the process.
     * Returns a handle that can unregister the callback, or null when the
     * system service is unavailable. No SSID or network identity is read.
     */
    fun watch(context: Context, onChange: (internetAvailable: Boolean) -> Unit): AutoCloseable? {
        val manager = runCatching {
            context.applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        }.getOrNull() ?: return null
        val callback = object : ConnectivityManager.NetworkCallback() {
            private fun emit() = onChange(snapshot(context).internetAvailable)
            override fun onAvailable(network: Network) = emit()
            override fun onLost(network: Network) = emit()
            override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) = emit()
        }
        return runCatching {
            manager.registerDefaultNetworkCallback(callback)
            AutoCloseable { runCatching { manager.unregisterNetworkCallback(callback) } }
        }.getOrNull()
    }

    private fun hasCapability(context: Context, capability: Int): Boolean =
        withCapabilities(context) { capabilities ->
            capabilities.hasCapability(capability) &&
                !capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
        }

    private fun hasTransport(context: Context, transport: Int): Boolean =
        withCapabilities(context) { it.hasTransport(transport) }

    private inline fun withCapabilities(
        context: Context,
        predicate: (NetworkCapabilities) -> Boolean,
    ): Boolean {
        val manager = runCatching {
            context.applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        }.getOrNull() ?: return false
        return runCatching {
            manager.activeNetwork?.let { network ->
                manager.getNetworkCapabilities(network)?.let(predicate)
            } == true
        }.getOrDefault(false)
    }
}
